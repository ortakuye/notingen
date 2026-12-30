defmodule EAnyPanel.Sources do
  @moduledoc """
  Connected accounts import posts as private notes. Nothing imported is
  published until the owner taps show. A later sync never republishes an
  item the owner hid, and never publishes on first connect.
  """

  import Ecto.Query
  alias EAnyPanel.{Blog, Hub, LinkPreview, Repo}
  alias EAnyPanel.Akis.Rss
  alias EAnyPanel.Sources.{Account, Fetch, Instagram, Item, Youtube}

  @poll_seconds 900

  def list_accounts(user_id) do
    Repo.all(
      from a in Account,
        where: a.user_id == ^user_id and a.status == "active",
        order_by: [asc: a.kind, asc: a.id]
    )
  end

  def waiting(user_id) do
    Repo.all(
      from i in Item,
        join: e in EAnyPanel.HubEntry,
        on: e.id == i.hub_entry_id,
        left_join: p in EAnyPanel.Blog.Post,
        on: p.hub_entry_id == e.id and p.status == "published",
        where: i.user_id == ^user_id and is_nil(p.id),
        order_by: [desc: i.inserted_at, desc: i.id],
        preload: [:hub_entry, :account],
        limit: 50
    )
  end

  def shown(user_id) do
    Repo.all(
      from i in Item,
        join: p in EAnyPanel.Blog.Post,
        on: p.hub_entry_id == i.hub_entry_id and p.status == "published",
        where: i.user_id == ^user_id,
        order_by: [desc: p.published_at, desc: i.id],
        preload: [:hub_entry],
        limit: 20
    )
  end

  def waiting_count(user_id) do
    Repo.aggregate(
      from(i in Item,
        left_join: p in EAnyPanel.Blog.Post,
        on: p.hub_entry_id == i.hub_entry_id and p.status == "published",
        where: i.user_id == ^user_id and not is_nil(i.hub_entry_id) and is_nil(p.id)
      ),
      :count
    )
  end

  def accept(user, input) do
    text = String.trim(to_string(input || ""))

    cond do
      text == "" ->
        {:error, :blank}

      youtube_channel?(text) ->
        connect_youtube(user, text)

      bluesky_profile?(text) ->
        connect_rss(user, bluesky_feed(text))

      mastodon_profile?(text) ->
        connect_rss(user, mastodon_feed(text))

      single_post?(text) ->
        import_link(user, text)

      true ->
        case connect_rss(user, text) do
          {:ok, account} -> {:ok, account}
          {:error, _} -> import_link(user, text)
        end
    end
  end

  def connect_youtube(user, input) do
    with {:ok, channel_id} <- Youtube.resolve(input) do
      upsert_account(user.id, "youtube", channel_id, %{
        label: "YouTube",
        feed_url: Youtube.feed_url(channel_id),
        external_id: channel_id
      })
      |> sync_after_connect(user)
    end
  end

  def connect_rss(user, input) do
    with {:ok, feed_url, title} <- discover_feed(input) do
      upsert_account(user.id, "rss", feed_url, %{
        label: title,
        feed_url: feed_url,
        external_id: feed_url
      })
      |> sync_after_connect(user)
    end
  end

  def connect_instagram(user, code, redirect_uri) do
    if Instagram.configured?() do
      with {:ok, short} <- Instagram.exchange_code(code, redirect_uri),
           token when is_binary(token) <-
             short["access_token"] || get_in(short, ["data", Access.at(0), "access_token"]),
           {:ok, long} <- Instagram.long_lived(token),
           long_token when is_binary(long_token) <- long["access_token"] do
        expires = DateTime.add(now(), long["expires_in"] || 5_183_944, :second)

        upsert_account(user.id, "instagram", "me", %{
          label: "Instagram",
          external_id: "me",
          access_token: long_token,
          token_expires_at: DateTime.truncate(expires, :second)
        })
        |> sync_after_connect(user)
      else
        _ -> {:error, :instagram_failed}
      end
    else
      {:error, :not_configured}
    end
  end

  def import_link(user, url, title \\ nil) do
    url = String.trim(to_string(url || ""))

    with {:ok, safe} <- EAnyPanel.HttpGuard.validate_url(url) do
      account = link_account(user.id)
      external = safe
      preview = safe_preview(safe)
      item_title = blank_to(title, youtube_title(safe) || preview[:title] || host(safe))
      body = link_body(safe, preview)

      ingest(user, account, %{
        external_id: external,
        source_url: safe,
        source_kind: source_kind_for(safe),
        title: item_title,
        body: body
      })
    else
      _ -> {:error, :invalid_url}
    end
  end

  def show(user, item_id) do
    with %Item{} = item <- get_item(user.id, item_id),
         note_id when is_integer(note_id) <- item.hub_entry_id do
      case Blog.get_site_for_user(user.id) do
        nil ->
          {:error, :no_blog}

        _site ->
          case Blog.publish(user, note_id) do
            {:ok, post} ->
              item |> Item.changeset(%{user_hidden: false}) |> Repo.update()
              {:ok, post}

            error ->
              error
          end
      end
    else
      _ -> {:error, :not_found}
    end
  end

  def hide(user, item_id) do
    with %Item{} = item <- get_item(user.id, item_id),
         note_id when is_integer(note_id) <- item.hub_entry_id do
      _ = Blog.unpublish(user, note_id)
      item |> Item.changeset(%{user_hidden: true}) |> Repo.update()
    else
      _ -> {:error, :not_found}
    end
  end

  def sync_account(user_id, account_id) do
    case Repo.get_by(Account, id: account_id, user_id: user_id, status: "active") do
      nil -> {:error, :not_found}
      account -> do_sync(account)
    end
  end

  def sync_due do
    now = now()

    Repo.all(
      from a in Account,
        where:
          a.status == "active" and a.kind in ^["youtube", "rss", "instagram"] and
            (is_nil(a.backoff_until) or a.backoff_until <= ^now)
    )
    |> Enum.each(fn account ->
      try do
        _ = do_sync(account)
      rescue
        _ -> mark_failure(account, "sync_failed")
      end
    end)

    :ok
  end

  def disconnect(user, account_id, keep_items?) do
    case Repo.get_by(Account, id: parse_id(account_id), user_id: user.id) do
      nil ->
        {:error, :not_found}

      account ->
        unless keep_items? do
          items = Repo.all(from i in Item, where: i.source_account_id == ^account.id)

          Enum.each(items, fn item ->
            if item.hub_entry_id do
              _ = Blog.unpublish(user, item.hub_entry_id)
              _ = Hub.delete(user.id, item.hub_entry_id)
            end

            Repo.delete(item)
          end)
        end

        account
        |> Account.changeset(%{status: "disconnected", access_token: nil})
        |> Repo.update()
    end
  end

  defp sync_after_connect({:ok, account}, _user) do
    _ = do_sync(account)
    {:ok, Repo.get!(Account, account.id)}
  end

  defp sync_after_connect(error, _user), do: error

  defp do_sync(%Account{kind: "youtube"} = account), do: sync_feed(account)
  defp do_sync(%Account{kind: "rss"} = account), do: sync_feed(account)
  defp do_sync(%Account{kind: "instagram"} = account), do: sync_instagram(account)
  defp do_sync(_), do: {:ok, :skipped}

  defp sync_feed(account) do
    case Fetch.get(account.feed_url) do
      {:ok, xml} ->
        case Rss.parse(Fetch.clip(xml)) do
          {:ok, %{items: items, title: title}} ->
            user = %{id: account.user_id}
            seen = MapSet.new(Enum.map(items, & &1.guid))

            Enum.each(items, fn entry ->
              ingest(user, account, %{
                external_id: entry.guid,
                source_url: entry.url || account.feed_url,
                source_kind: account.kind,
                title: entry.title,
                body: feed_body(entry)
              })
            end)

            mark_missing(account, seen)
            mark_success(account, title)
            {:ok, length(items)}

          _ ->
            mark_failure(account, "feed_parse")
            {:error, :feed_parse}
        end

      _ ->
        mark_failure(account, "feed_fetch")
        {:error, :feed_fetch}
    end
  end

  defp sync_instagram(account) do
    account = maybe_refresh(account)

    case Instagram.media(account.access_token) do
      {:ok, %{"data" => media}} when is_list(media) ->
        user = %{id: account.user_id}
        seen = MapSet.new(Enum.map(media, & &1["id"]))

        Enum.each(media, fn media ->
          ingest(user, account, %{
            external_id: media["id"],
            source_url: media["permalink"] || "",
            source_kind: "instagram",
            title: caption_title(media["caption"]),
            body: instagram_body(media)
          })
        end)

        mark_missing(account, seen)
        mark_success(account, "Instagram")
        {:ok, length(media)}

      _ ->
        mark_failure(account, "instagram_sync")
        {:error, :instagram_sync}
    end
  end

  defp ingest(user, account, attrs) do
    user_id = user.id

    existing =
      Repo.get_by(Item,
        user_id: user_id,
        source_kind: attrs.source_kind,
        external_id: attrs.external_id
      )

    case existing do
      %Item{} = item ->
        # Re-sync updates the private note only. It never publishes.
        if item.hub_entry_id do
          _ =
            Hub.save(user_id, item.hub_entry_id, %{
              "title" => attrs.title,
              "body" => attrs.body,
              "url" => attrs.source_url
            })
        end

        item
        |> Item.changeset(%{source_deleted: false, source_url: attrs.source_url})
        |> Repo.update()

      nil ->
        {:ok, note} =
          Hub.save(user_id, nil, %{
            "kind" => "note",
            "title" => attrs.title,
            "body" => attrs.body,
            "url" => safe_note_url(attrs.source_url),
            "tags" => attrs.source_kind,
            "status" => "open"
          })

        %Item{}
        |> Item.changeset(%{
          user_id: user_id,
          source_account_id: account && account.id,
          hub_entry_id: note.id,
          external_id: attrs.external_id,
          source_url: attrs.source_url || "",
          source_kind: attrs.source_kind,
          user_hidden: false
        })
        |> Repo.insert()
    end
  end

  defp mark_missing(account, seen) do
    items = Repo.all(from i in Item, where: i.source_account_id == ^account.id)

    Enum.each(items, fn item ->
      if item.external_id not in seen do
        item |> Item.changeset(%{source_deleted: true}) |> Repo.update()
      end
    end)
  end

  defp discover_feed(input) do
    url = normalize_url(input)

    with {:ok, safe} <- EAnyPanel.HttpGuard.prepare(url),
         {:ok, body} <- Fetch.get(safe) do
      body = Fetch.clip(body)

      cond do
        feed_xml?(body) ->
          {:ok, safe, feed_title(body)}

        feed = feed_link(body) ->
          abs = safe |> URI.merge(feed) |> URI.to_string()

          case EAnyPanel.HttpGuard.prepare(abs) do
            {:ok, feed_url} -> {:ok, feed_url, host(feed_url)}
            _ -> {:error, :feed_not_found}
          end

        true ->
          try_common_feeds(safe)
      end
    else
      _ -> {:error, :invalid_url}
    end
  end

  defp try_common_feeds(site) do
    candidates = ["/feed", "/rss", "/rss.xml", "/atom.xml", "/feed.xml", "/feeds/posts/default"]

    Enum.find_value(candidates, {:error, :feed_not_found}, fn path ->
      url = site |> URI.merge(path) |> URI.to_string()

      with {:ok, safe} <- EAnyPanel.HttpGuard.prepare(url),
           {:ok, body} <- Fetch.get(safe),
           true <- feed_xml?(body) do
        {:ok, safe, feed_title(body)}
      else
        _ -> nil
      end
    end)
  end

  defp feed_xml?(body) when is_binary(body) do
    String.contains?(body, "<rss") or String.contains?(body, "<feed") or
      String.contains?(body, "<channel")
  end

  defp feed_xml?(_), do: false

  defp feed_title(body) do
    case Rss.parse(body) do
      {:ok, %{title: title}} when is_binary(title) and title != "" -> title
      _ -> "Blog"
    end
  end

  defp feed_link(html) do
    case Regex.run(
           ~r/<link[^>]+type=["']application\/(?:rss|atom)\+xml["'][^>]+href=["']([^"']+)["']/i,
           html
         ) ||
           Regex.run(
             ~r/<link[^>]+href=["']([^"']+)["'][^>]+type=["']application\/(?:rss|atom)\+xml["']/i,
             html
           ) do
      [_, href] -> href
      _ -> nil
    end
  end

  defp upsert_account(user_id, kind, external_id, attrs) do
    case Repo.get_by(Account, user_id: user_id, kind: kind, external_id: external_id) do
      nil ->
        %Account{user_id: user_id}
        |> Account.changeset(Map.merge(attrs, %{kind: kind, status: "active"}))
        |> Repo.insert()

      account ->
        account
        |> Account.changeset(
          Map.merge(attrs, %{status: "active", failure_count: 0, backoff_until: nil})
        )
        |> Repo.update()
    end
  end

  defp link_account(user_id) do
    case Repo.get_by(Account, user_id: user_id, kind: "link", external_id: "links") do
      nil ->
        {:ok, account} =
          %Account{user_id: user_id}
          |> Account.changeset(%{
            kind: "link",
            label: "Paylaşılan bağlantılar",
            external_id: "links",
            status: "active"
          })
          |> Repo.insert()

        account

      account ->
        account
    end
  end

  defp youtube_title(url) do
    host = host(url)

    if String.contains?(host, "youtube.") or host == "youtu.be" do
      endpoint = "https://www.youtube.com/oembed?format=json&url=" <> URI.encode_www_form(url)

      case Req.get(endpoint, receive_timeout: 4_000) do
        {:ok, %{status: 200, body: %{"title" => title}}} when is_binary(title) and title != "" ->
          title

        _ ->
          nil
      end
    end
  rescue
    _ -> nil
  end

  defp safe_preview(url) do
    case LinkPreview.card(url) do
      %{title: title} = card -> %{title: title, description: card[:description]}
      _ -> %{}
    end
  rescue
    _ -> %{}
  end

  defp link_body(url, preview) do
    desc = preview[:description] || ""
    String.trim("#{desc}\n\n#{url}")
  end

  defp feed_body(entry) do
    url = entry.url || ""
    String.trim("#{entry.body || ""}\n\n#{url}")
  end

  defp instagram_body(media) do
    caption = media["caption"] || ""
    link = media["permalink"] || ""
    String.trim("#{caption}\n\n#{link}")
  end

  defp caption_title(nil), do: "Instagram"
  defp caption_title(""), do: "Instagram"

  defp caption_title(caption) do
    caption |> String.split("\n") |> List.first() |> String.slice(0, 80)
  end

  defp youtube_channel?(text) do
    String.contains?(text, "youtube.com/") and not String.contains?(text, "watch") and
      not String.contains?(text, "/shorts/")
  end

  defp bluesky_profile?(text),
    do: String.contains?(text, "bsky.app/profile/") and not String.contains?(text, "/post/")

  defp bluesky_feed(text) do
    handle = text |> String.split("/profile/") |> List.last() |> String.split("/") |> List.first()
    "https://bsky.app/profile/#{handle}/rss"
  end

  defp mastodon_profile?(text) do
    uri = URI.parse(normalize_url(text))
    path = uri.path || ""
    String.match?(path, ~r"^/@[^/]+/?$")
  end

  defp mastodon_feed(text) do
    url = normalize_url(text) |> String.trim_trailing("/")
    url <> ".rss"
  end

  defp single_post?(text) do
    not is_nil(EAnyPanel.Sources.Embed.detect(text)) or
      String.contains?(text, "/posts/") or String.contains?(text, "/status/") or
      String.contains?(text, "/p/") or String.contains?(text, "/post/")
  end

  defp source_kind_for(url) do
    host = host(url)

    cond do
      String.contains?(host, "linkedin.") -> "linkedin"
      String.contains?(host, "instagram.") -> "instagram"
      String.contains?(host, "youtube.") or host == "youtu.be" -> "youtube"
      true -> "link"
    end
  end

  defp maybe_refresh(%Account{access_token: token, token_expires_at: expires} = account)
       when is_binary(token) do
    soon = DateTime.add(now(), 7 * 24 * 3600, :second)

    if is_nil(expires) or DateTime.compare(expires, soon) == :lt do
      case Instagram.refresh(token) do
        {:ok, %{"access_token" => new_token} = body} ->
          expires_at =
            DateTime.utc_now()
            |> DateTime.add(body["expires_in"] || 5_183_944, :second)
            |> DateTime.truncate(:second)

          {:ok, updated} =
            account
            |> Account.changeset(%{access_token: new_token, token_expires_at: expires_at})
            |> Repo.update()

          updated

        _ ->
          account
      end
    else
      account
    end
  end

  defp maybe_refresh(account), do: account

  defp mark_success(account, title) do
    label =
      if is_binary(title) and title != "", do: String.slice(title, 0, 80), else: account.label

    account
    |> Account.changeset(%{
      label: label,
      last_sync_at: now(),
      last_error: nil,
      failure_count: 0,
      backoff_until: nil
    })
    |> Repo.update()
  end

  defp mark_failure(account, reason) do
    failures = (account.failure_count || 0) + 1
    delay = min(@poll_seconds * Integer.pow(2, min(failures, 5)), 6 * 3600)

    account
    |> Account.changeset(%{
      last_error: reason,
      failure_count: failures,
      backoff_until: DateTime.add(now(), delay, :second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  defp get_item(user_id, id) do
    Repo.get_by(Item, id: parse_id(id), user_id: user_id)
  end

  defp safe_note_url(url) when is_binary(url) do
    if String.match?(url, ~r/^https?:\/\/[^\s]+$/i), do: url, else: nil
  end

  defp safe_note_url(_), do: nil

  defp normalize_url(input) do
    text = String.trim(to_string(input || ""))
    if String.starts_with?(text, "http"), do: text, else: "https://" <> text
  end

  defp host(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> host
      _ -> "link"
    end
  end

  defp blank_to(nil, fallback), do: fallback
  defp blank_to("", fallback), do: fallback
  defp blank_to(value, _fallback), do: value

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> int
      _ -> -1
    end
  end

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)
end
