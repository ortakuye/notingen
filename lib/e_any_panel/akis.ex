defmodule EAnyPanel.Akis do
  @moduledoc """
  Optional note-themed Akış. Personal RSS and pins stay private.
  Ortak Akış only shows items the owner explicitly published.
  Passwords never enter the feed.
  """

  import Ecto.Query
  alias EAnyPanel.{Accounts, Capabilities, Content, Hub, HttpGuard, Messaging, Privacy, Repo}
  alias EAnyPanel.Akis.{Annotation, Feed, Item, Post, Preview, Rss, Vote}

  @capability "akis"
  @cache_seconds 900
  @http_timeout 6_000
  @categories ~w(Fikir Uygulama Oyun Video Senaryo Not)

  def capability_id, do: @capability
  def categories, do: @categories

  def enabled?(user_id) when is_integer(user_id), do: Capabilities.enabled?(user_id, @capability)
  def enabled?(_), do: false

  def require_enabled(user_id) do
    if enabled?(user_id), do: :ok, else: {:error, :capability_disabled}
  end

  def list_feeds(user_id) do
    Repo.all(from f in Feed, where: f.user_id == ^user_id, order_by: [asc: f.title, asc: f.id])
  end

  def add_feed(user_id, url) when is_integer(user_id) do
    with :ok <- require_enabled(user_id),
         {:ok, safe} <- HttpGuard.validate_url(to_string(url || "")) do
      case Repo.get_by(Feed, user_id: user_id, url: safe) do
        %Feed{} = feed ->
          refresh_feed(user_id, feed.id, force: true)

        nil ->
          %Feed{user_id: user_id}
          |> Feed.changeset(%{url: safe, title: host_title(safe), status: "ok"})
          |> Repo.insert()
          |> case do
            {:ok, feed} -> refresh_feed(user_id, feed.id, force: true)
            error -> error
          end
      end
    else
      {:error, :capability_disabled} = err -> err
      _ -> {:error, :invalid_url}
    end
  end

  def remove_feed(user_id, feed_id) do
    with :ok <- require_enabled(user_id),
         %Feed{} = feed <- Repo.get_by(Feed, id: parse_id(feed_id), user_id: user_id) do
      Repo.delete(feed)
    else
      {:error, :capability_disabled} = err -> err
      _ -> {:error, :not_found}
    end
  end

  def refresh_feeds(user_id, opts \\ []) do
    with :ok <- require_enabled(user_id) do
      results =
        list_feeds(user_id)
        |> Enum.map(fn feed -> refresh_feed(user_id, feed.id, opts) end)

      {:ok, results}
    end
  end

  def refresh_feed(user_id, feed_id, opts \\ []) do
    force? = Keyword.get(opts, :force, false)

    with :ok <- require_enabled(user_id),
         %Feed{} = feed <- Repo.get_by(Feed, id: parse_id(feed_id), user_id: user_id) do
      if !force? and fresh?(feed) do
        {:ok, feed}
      else
        do_refresh_feed(feed)
      end
    else
      {:error, :capability_disabled} = err -> err
      _ -> {:error, :not_found}
    end
  end

  def pin_url(user_id, url, opts \\ []) do
    title_hint = Keyword.get(opts, :title)
    source = Keyword.get(opts, :source, "pin")
    tags = Keyword.get(opts, :tags, "")
    note = Keyword.get(opts, :note, "")

    with :ok <- require_enabled(user_id),
         {:ok, meta} <- Preview.fetch(to_string(url || "")) do
      case existing_pin(user_id, meta.url) do
        %Item{} = item ->
          {:ok, item}

        nil ->
          insert_pin(user_id, meta, title_hint, source, tags, note)
      end
    else
      {:error, :capability_disabled} = err -> err
      {:error, :blocked_url} -> {:error, :blocked_url}
      _ -> {:error, :invalid_url}
    end
  end

  defp existing_pin(user_id, url) do
    Repo.one(
      from i in Item,
        where: i.user_id == ^user_id and i.url == ^url and i.source in ["pin", "share"],
        order_by: [desc: i.id],
        limit: 1
    )
  end

  defp insert_pin(user_id, meta, title_hint, source, tags, note) do
    title = present(title_hint) || meta.title
    now = now()

    attrs = %{
      source: source,
      guid: meta.url,
      url: meta.url,
      title: title,
      body: meta.description || "",
      image_url: meta.image_url,
      domain: meta.domain,
      favicon_url: meta.favicon_url,
      tags: normalize_tags(tags),
      category: category_for(meta.domain, title),
      personal_note: to_string(note || ""),
      published_at: now
    }

    %Item{user_id: user_id}
    |> Item.changeset(attrs)
    |> Repo.insert()
  end

  def list_personal(user_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 60)

    items =
      Repo.all(
        from i in Item,
          where: i.user_id == ^user_id,
          order_by: [desc: i.published_at, desc: i.id],
          limit: ^limit
      )

    decorate_items(user_id, items)
  end

  def list_shared(user_id, opts \\ []) do
    category = present(Keyword.get(opts, :category))
    hashtag = normalize_hashtag(Keyword.get(opts, :hashtag))
    sort = Keyword.get(opts, :sort, "yeni")
    limit = Keyword.get(opts, :limit, 60)

    query =
      from p in Post,
        where: is_nil(p.revoked_at),
        preload: [:user],
        limit: ^limit

    query =
      if category && category in @categories do
        from p in query, where: p.category == ^category
      else
        query
      end

    query =
      case sort do
        "oylar" ->
          from p in query, order_by: [desc: p.vote_count, desc: p.published_at, desc: p.id]

        _ ->
          from p in query, order_by: [desc: p.published_at, desc: p.id]
      end

    posts = Repo.all(query)

    posts =
      if hashtag do
        Enum.filter(posts, &has_hashtag?(&1, hashtag))
      else
        posts
      end

    decorate_posts(user_id, posts)
  end

  def publish_item(user_id, item_id, attrs \\ %{}) do
    with :ok <- require_enabled(user_id),
         %Item{} = item <- Repo.get_by(Item, id: parse_id(item_id), user_id: user_id) do
      category = pick_category(attrs["category"] || attrs[:category] || item.category)
      tags = normalize_tags(attrs["tags"] || attrs[:tags] || item.tags)
      now = now()

      post_attrs = %{
        item_id: item.id,
        hub_entry_id: item.hub_entry_id,
        title: item.title,
        body: item.body,
        url: item.url,
        image_url: item.image_url,
        domain: item.domain,
        favicon_url: item.favicon_url,
        tags: tags,
        category: category,
        published_at: now,
        revoked_at: nil
      }

      case live_post_for_item(item.id) do
        nil ->
          %Post{user_id: user_id} |> Post.changeset(post_attrs) |> Repo.insert()

        post ->
          post |> Post.changeset(post_attrs) |> Repo.update()
      end
    else
      {:error, :capability_disabled} = err -> err
      _ -> {:error, :not_found}
    end
  end

  def unpublish_item(user_id, item_id) do
    with :ok <- require_enabled(user_id),
         %Item{} = item <- Repo.get_by(Item, id: parse_id(item_id), user_id: user_id),
         %Post{} = post <- live_post_for_item(item.id) do
      revoke_post(post)
    else
      {:error, :capability_disabled} = err -> err
      nil -> {:ok, :already_private}
      _ -> {:error, :not_found}
    end
  end

  def publish_note(user_id, note_id, attrs \\ %{}) do
    with :ok <- require_enabled(user_id),
         {:ok, note} <- fetch_own_note(user_id, note_id),
         :ok <- refuse_secrets(user_id, note) do
      category = pick_category(attrs["category"] || attrs[:category] || "Fikir")
      tags = normalize_tags(attrs["tags"] || attrs[:tags] || note.tags || "")
      now = now()

      {:ok, item} =
        %Item{user_id: user_id}
        |> Item.changeset(%{
          source: "note",
          hub_entry_id: note.id,
          guid: "note-#{note.id}-#{System.unique_integer([:positive])}",
          url: note.url,
          title: note.title || "Not",
          body: String.slice(to_string(note.body || ""), 0, 4000),
          tags: tags,
          category: category,
          published_at: now
        })
        |> Repo.insert()

      %Post{user_id: user_id}
      |> Post.changeset(%{
        item_id: item.id,
        hub_entry_id: note.id,
        title: item.title,
        body: item.body,
        url: item.url,
        tags: tags,
        category: category,
        published_at: now
      })
      |> Repo.insert()
    end
  end

  def publish_idea(user_id, attrs) when is_map(attrs) do
    title = present(attrs["title"] || attrs[:title]) || "Fikir"
    body = to_string(attrs["body"] || attrs[:body] || "")
    category = pick_category(attrs["category"] || attrs[:category] || "Fikir")
    tags = normalize_tags(attrs["tags"] || attrs[:tags] || "")

    with :ok <- require_enabled(user_id),
         {:ok, note} <-
           Hub.save(user_id, nil, %{
             "kind" => "note",
             "title" => title,
             "body" => body,
             "tags" => tags,
             "status" => "open",
             "minutes" => 0
           }) do
      publish_note(user_id, note.id, %{"category" => category, "tags" => tags})
    end
  end

  def unpublish_post(user_id, post_id) do
    with :ok <- require_enabled(user_id),
         %Post{} = post <- Repo.get_by(Post, id: parse_id(post_id), user_id: user_id) do
      revoke_post(post)
    else
      {:error, :capability_disabled} = err -> err
      _ -> {:error, :not_found}
    end
  end

  def toggle_vote(user_id, kind, id) when kind in ~w(item post) do
    with :ok <- require_enabled(user_id),
         {:ok, target} <- fetch_votable(user_id, kind, parse_id(id)) do
      existing =
        Repo.get_by(Vote, user_id: user_id, target_kind: kind, target_id: target.id)

      case existing do
        %Vote{} = vote ->
          Repo.delete!(vote)
          bump_votes(kind, target.id, -1)
          {:ok, :unvoted}

        nil ->
          %Vote{user_id: user_id}
          |> Vote.changeset(%{target_kind: kind, target_id: target.id})
          |> Repo.insert()
          |> case do
            {:ok, _} ->
              bump_votes(kind, target.id, 1)
              {:ok, :voted}

            {:error, _} ->
              {:ok, :voted}
          end
      end
    end
  end

  def add_annotation(user_id, kind, id, body) when kind in ~w(item post) do
    text = body |> to_string() |> String.trim()

    with :ok <- require_enabled(user_id),
         true <- text != "",
         {:ok, target} <- fetch_annotatable(user_id, kind, parse_id(id)) do
      %Annotation{user_id: user_id}
      |> Annotation.changeset(%{target_kind: kind, target_id: target.id, body: text})
      |> Repo.insert()
    else
      false -> {:error, :empty}
      other -> other
    end
  end

  def pin_to_notes(user_id, kind, id, extra_note \\ "") when kind in ~w(item post) do
    with :ok <- require_enabled(user_id),
         {:ok, card} <- fetch_card(user_id, kind, parse_id(id)) do
      tags = merge_tags(card.tags, card.category)
      body = note_body(card, extra_note)

      Hub.save(user_id, nil, %{
        "kind" => "note",
        "title" => card.title || "Pin",
        "body" => body,
        "url" => card.url,
        "tags" => tags,
        "category" => card.category,
        "status" => "open",
        "minutes" => 0
      })
    end
  end

  def send_to_friend(user_id, peer_id, kind, id, extra_note \\ "") when kind in ~w(item post) do
    peer_id = parse_id(peer_id)

    with :ok <- require_enabled(user_id),
         true <- is_integer(peer_id) and peer_id != user_id,
         %{} <- Accounts.get_user(peer_id),
         {:ok, card} <- fetch_card(user_id, kind, parse_id(id)),
         {:ok, conv} <- Messaging.ensure_direct(user_id, peer_id) do
      body = share_body(card, extra_note)

      case Messaging.send_message(user_id, conv.id, body) do
        {:ok, msg} -> {:ok, msg}
        {:ok, msg, _payload} -> {:ok, msg}
        %{id: _} = msg -> {:ok, msg}
        other -> other
      end
    else
      false -> {:error, :invalid_peer}
      nil -> {:error, :invalid_peer}
      other -> other
    end
  end

  def recent_notes(user_id, limit \\ 20) do
    Hub.list(user_id, "note", "", "")
    |> Enum.reject(&secret_note?(user_id, &1))
    |> Enum.take(limit)
  end

  defp do_refresh_feed(feed) do
    case fetch_body(feed.url) do
      {:ok, body} ->
        case Rss.parse(body) do
          {:ok, parsed} ->
            title = present(parsed.title) || feed.title || host_title(feed.url)
            Enum.each(parsed.items, &upsert_rss_item(feed, &1))

            feed
            |> Feed.changeset(%{
              title: title,
              last_fetched_at: now(),
              last_error: "",
              status: "ok"
            })
            |> Repo.update()

          {:error, reason} ->
            mark_feed_error(feed, "Akış okunamadı (#{reason})")
        end

      {:error, reason} ->
        mark_feed_error(feed, error_text(reason))
    end
  end

  defp upsert_rss_item(feed, entry) do
    guid = present(entry.guid) || present(entry.url) || entry.title

    attrs = %{
      feed_id: feed.id,
      source: "rss",
      guid: guid,
      url: entry.url,
      title: entry.title || "Başlıksız",
      body: entry.body || "",
      domain: entry.url && EAnyPanel.LinkPreview.domain(entry.url),
      category: "Not",
      published_at: entry.published_at || now()
    }

    case Repo.get_by(Item, user_id: feed.user_id, feed_id: feed.id, guid: guid) do
      nil ->
        %Item{user_id: feed.user_id} |> Item.changeset(attrs) |> Repo.insert()

      item ->
        item
        |> Item.changeset(Map.take(attrs, [:title, :body, :url, :published_at, :domain]))
        |> Repo.update()
    end
  end

  defp mark_feed_error(feed, message) do
    feed
    |> Feed.changeset(%{last_error: String.slice(message, 0, 250), status: "error"})
    |> Repo.update()
  end

  defp fetch_body(url) do
    case Application.get_env(:e_any_panel, :akis_http_fun) do
      fun when is_function(fun, 1) ->
        fun.(url)

      _ ->
        task = Task.async(fn -> EAnyPanel.HttpClient.get_public(url) end)

        case Task.yield(task, @http_timeout) || Task.shutdown(task, :brutal_kill) do
          {:ok, result} -> result
          nil -> {:error, :timeout}
        end
    end
  end

  defp decorate_items(user_id, items) do
    ids = Enum.map(items, & &1.id)
    votes = voted_ids(user_id, "item", ids)
    notes = annotations_for("item", ids)
    published = published_item_ids(ids)

    Enum.map(items, fn item ->
      %{
        stream_id: "item-#{item.id}",
        kind: "item",
        id: "item-#{item.id}",
        record_id: item.id,
        title: item.title,
        body: item.body,
        url: item.url,
        image_url: item.image_url,
        domain: item.domain,
        tags: item.tags,
        category: item.category,
        personal_note: item.personal_note,
        vote_count: item.vote_count,
        voted?: MapSet.member?(votes, item.id),
        annotations: Map.get(notes, item.id, []),
        published?: MapSet.member?(published, item.id),
        source: item.source,
        author: nil,
        published_at: item.published_at
      }
    end)
  end

  defp decorate_posts(user_id, posts) do
    ids = Enum.map(posts, & &1.id)
    votes = voted_ids(user_id, "post", ids)
    notes = annotations_for("post", ids)

    Enum.map(posts, fn post ->
      %{
        stream_id: "post-#{post.id}",
        kind: "post",
        id: "post-#{post.id}",
        record_id: post.id,
        title: post.title,
        body: post.body,
        url: post.url,
        image_url: post.image_url,
        domain: post.domain,
        tags: post.tags,
        category: post.category,
        personal_note: "",
        vote_count: post.vote_count,
        voted?: MapSet.member?(votes, post.id),
        annotations: Map.get(notes, post.id, []),
        published?: true,
        source: "shared",
        author: author_label(post.user),
        published_at: post.published_at,
        mine?: post.user_id == user_id
      }
    end)
  end

  defp voted_ids(_user_id, _kind, []), do: MapSet.new()

  defp voted_ids(user_id, kind, ids) do
    Repo.all(
      from v in Vote,
        where: v.user_id == ^user_id and v.target_kind == ^kind and v.target_id in ^ids,
        select: v.target_id
    )
    |> MapSet.new()
  end

  defp annotations_for(_kind, []), do: %{}

  defp annotations_for(kind, ids) do
    Repo.all(
      from a in Annotation,
        where: a.target_kind == ^kind and a.target_id in ^ids,
        order_by: [asc: a.id],
        preload: [:user]
    )
    |> Enum.group_by(& &1.target_id)
  end

  defp published_item_ids([]), do: MapSet.new()

  defp published_item_ids(ids) do
    Repo.all(
      from p in Post,
        where: p.item_id in ^ids and is_nil(p.revoked_at),
        select: p.item_id
    )
    |> MapSet.new()
  end

  defp fetch_votable(user_id, "item", id) do
    case Repo.get_by(Item, id: id, user_id: user_id) do
      %Item{} = item -> {:ok, item}
      _ -> {:error, :not_found}
    end
  end

  defp fetch_votable(_user_id, "post", id) do
    case Repo.get(Post, id) do
      %Post{revoked_at: nil} = post -> {:ok, post}
      _ -> {:error, :not_found}
    end
  end

  defp fetch_annotatable(user_id, kind, id), do: fetch_votable(user_id, kind, id)
  defp fetch_card(user_id, kind, id), do: fetch_votable(user_id, kind, id)

  defp bump_votes("item", id, delta) do
    from(i in Item, where: i.id == ^id)
    |> Repo.update_all(inc: [vote_count: delta])
  end

  defp bump_votes("post", id, delta) do
    from(p in Post, where: p.id == ^id)
    |> Repo.update_all(inc: [vote_count: delta])
  end

  defp live_post_for_item(item_id) do
    Repo.one(from p in Post, where: p.item_id == ^item_id and is_nil(p.revoked_at), limit: 1)
  end

  defp revoke_post(post) do
    post
    |> Post.changeset(%{revoked_at: now()})
    |> Repo.update()
  end

  defp fetch_own_note(user_id, note_id) do
    try do
      {:ok, Hub.get!(user_id, parse_id(note_id))}
    rescue
      Ecto.NoResultsError -> {:error, :not_found}
    end
  end

  defp refuse_secrets(user_id, note) do
    if secret_note?(user_id, note), do: {:error, :not_shareable}, else: :ok
  end

  defp secret_note?(user_id, note) do
    Privacy.never_shareable?(note) or
      Enum.any?(Content.list_blocks(user_id, note.id), &Privacy.never_shareable?/1)
  end

  defp note_body(card, extra_note) do
    [
      present(extra_note),
      present(Map.get(card, :personal_note)),
      present(Map.get(card, :body)),
      Map.get(card, :url) && "Kaynak: #{card.url}",
      Map.get(card, :tags) not in [nil, ""] && card.tags
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n\n")
  end

  defp share_body(card, extra_note) do
    [
      present(extra_note),
      card.title,
      card.url
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n")
  end

  defp merge_tags(tags, category) do
    hash = if present(category), do: "#" <> category, else: nil
    normalize_tags(Enum.join(Enum.reject([tags, hash], &is_nil/1), " "))
  end

  defp has_hashtag?(post, hashtag) do
    blob =
      [post.tags, post.title, post.body, post.category]
      |> Enum.map(&to_string(&1 || ""))
      |> Enum.join(" ")
      |> String.downcase()

    String.contains?(blob, "#" <> hashtag) or String.contains?(blob, hashtag)
  end

  defp normalize_hashtag(nil), do: nil
  defp normalize_hashtag(""), do: nil

  defp normalize_hashtag(value) do
    value
    |> to_string()
    |> String.trim()
    |> String.trim_leading("#")
    |> String.downcase()
    |> case do
      "" -> nil
      tag -> tag
    end
  end

  defp category_for(domain, title) do
    host = to_string(domain || "")
    text = String.downcase(to_string(title || ""))

    cond do
      String.contains?(host, "youtube") or String.contains?(host, "tiktok") or
          String.contains?(host, "vimeo") ->
        "Video"

      String.contains?(text, "oyun") ->
        "Oyun"

      true ->
        "Not"
    end
  end

  defp pick_category(value) do
    value = to_string(value || "Not")
    if value in @categories, do: value, else: "Not"
  end

  defp normalize_tags(nil), do: ""

  defp normalize_tags(tags) do
    tags
    |> to_string()
    |> String.split(~r/[\s,]+/, trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
    |> Enum.join(" ")
    |> String.slice(0, 250)
  end

  defp fresh?(%Feed{last_fetched_at: nil}), do: false

  defp fresh?(%Feed{last_fetched_at: at, status: "ok"}) do
    DateTime.diff(now(), at, :second) < @cache_seconds
  end

  defp fresh?(_), do: false

  defp host_title(url) do
    EAnyPanel.LinkPreview.domain(url) || url
  end

  defp error_text(:timeout), do: "Zaman aşımı"
  defp error_text(:blocked_url), do: "Bu adres alınamaz"
  defp error_text(_), do: "Kaynak yanıt vermedi"

  defp author_label(nil), do: "Birisi"
  defp author_label(%{display_name: name}) when is_binary(name) and name != "", do: name
  defp author_label(%{email: email}) when is_binary(email), do: email
  defp author_label(_), do: "Birisi"

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {int, ""} -> int
      _ -> nil
    end
  end

  defp parse_id(_), do: nil

  defp present(nil), do: nil
  defp present(""), do: nil

  defp present(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp present(value), do: value

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)
end
