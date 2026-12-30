defmodule EAnyPanel.Blog do
  @moduledoc """
  Published notes as a public blog. Private by default. Only the note owner
  can publish. Public pages read a snapshot taken at publish time, so later
  autosaves stay private until the owner taps update.
  """

  import Ecto.Query
  alias EAnyPanel.{Accounts, Content, Hub, HubEntry, Repo}
  alias EAnyPanel.Blog.{Avatar, Cache, Dns, Handle, Html, Media, Post, Report, Site}

  @page_size 12
  @publish_limit 20
  @publish_window_ms 3_600_000

  def page_size, do: @page_size

  def get_site_for_user(user_id) when is_integer(user_id) do
    Repo.get_by(Site, user_id: user_id)
  end

  def get_site_for_user(_), do: nil

  def get_public_site(handle) when is_binary(handle) do
    handle = Handle.normalize(handle)

    Repo.one(
      from s in Site,
        where: s.handle == ^handle and s.status == "active"
    )
  end

  def get_public_site(_), do: nil

  def get_site_by_domain(domain) when is_binary(domain) do
    domain = normalize_domain(domain)

    Repo.one(
      from s in Site,
        where:
          s.custom_domain == ^domain and s.status == "active" and not is_nil(s.domain_verified_at)
    )
  end

  def get_site_by_domain(_), do: nil

  def activate(user, handle, attrs \\ %{}) do
    with :ok <- registered?(user),
         {:ok, handle} <- claimable_handle(user, handle) do
      now_name = attrs["display_name"] || attrs[:display_name] || default_name(user)

      case get_site_for_user(user.id) do
        nil ->
          %Site{user_id: user.id}
          |> Site.changeset(%{
            handle: handle,
            display_name: now_name,
            bio: attrs["bio"] || "",
            links: attrs["links"] || "",
            status: "active"
          })
          |> Repo.insert()
          |> tap_ok(&bump/1)

        site ->
          site
          |> Site.changeset(%{handle: handle, display_name: now_name, status: "active"})
          |> Repo.update()
          |> tap_ok(&bump/1)
      end
    end
  end

  def set_avatar(user, filename, bytes, content_type) do
    with %Site{} = site <- get_site_for_user(user.id) || {:error, :no_blog},
         {:ok, meta} <- Media.inspect_upload(filename, bytes, content_type),
         true <- meta.kind == "photo" || {:error, :unsupported_type} do
      clean = Media.strip_for_public(meta, bytes)
      token = :crypto.strong_rand_bytes(18) |> Base.url_encode64(padding: false)
      rel = Path.join(["blog-media", "avatar-#{token}#{meta.ext}"])
      path = Media.write_public_path(user.id, rel)

      if is_nil(path) do
        {:error, :unsafe_path}
      else
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, clean)

        avatar =
          case Repo.get_by(Avatar, user_id: user.id) do
            nil -> %Avatar{user_id: user.id}
            existing -> existing
          end

        {:ok, _} =
          avatar
          |> Avatar.changeset(%{
            token: token,
            content_type: meta.content_type,
            byte_size: byte_size(clean),
            relpath: rel
          })
          |> Repo.insert_or_update()

        site
        |> Site.changeset(%{avatar_token: token})
        |> Repo.update()
        |> tap_ok(&bump/1)
      end
    else
      {:error, reason} -> {:error, reason}
      false -> {:error, :unsupported_type}
      nil -> {:error, :no_blog}
    end
  end

  def avatar_file(token) when is_binary(token) do
    case Repo.get_by(Avatar, token: token) do
      nil ->
        {:error, :not_found}

      avatar ->
        site = get_site_for_user(avatar.user_id)

        if site && site.status == "active" && site.avatar_token == token do
          case Media.abs_path(avatar.user_id, avatar.relpath) do
            nil -> {:error, :not_found}
            path -> {:ok, path, avatar.content_type}
          end
        else
          {:error, :not_found}
        end
    end
  end

  def avatar_file(_), do: {:error, :not_found}

  def update_profile(user, attrs) do
    case get_site_for_user(user.id) do
      nil ->
        {:error, :no_blog}

      site ->
        site
        |> Site.changeset(%{
          display_name: attrs["display_name"] || site.display_name,
          bio: attrs["bio"] || site.bio,
          links: sanitize_links(attrs["links"] || site.links)
        })
        |> Repo.update()
        |> tap_ok(&bump/1)
    end
  end

  def change_handle(user, raw) do
    with %Site{} = site <- get_site_for_user(user.id) || {:error, :no_blog},
         {:ok, handle} <- claimable_handle(user, raw) do
      site
      |> Site.changeset(%{handle: handle})
      |> Repo.update()
      |> tap_ok(&bump/1)
    end
  end

  def published_post_for_note(user_id, note_id) do
    Repo.one(
      from p in Post,
        where: p.user_id == ^user_id and p.hub_entry_id == ^note_id and p.status == "published"
    )
  end

  def publish(actor, note_id, opts \\ %{}) do
    with %HubEntry{} = note <- Hub.get(actor.id, note_id) || {:error, :not_found},
         :ok <- owner_only(actor, note),
         :ok <- rate_publish(actor.id),
         %Site{status: "active"} = site <- get_site_for_user(actor.id) || {:error, :no_blog},
         :ok <- publishable(actor.id, note) do
      snapshot = snapshot(site, note, opts)
      existing = Repo.get_by(Post, hub_entry_id: note.id)

      result =
        case existing do
          nil ->
            %Post{}
            |> Post.changeset(snapshot)
            |> Repo.insert()

          %Post{user_id: user_id} = post when user_id == actor.id ->
            post
            |> Post.changeset(Map.put(snapshot, :slug, post.slug))
            |> Repo.update()

          _ ->
            {:error, :forbidden}
        end

      tap_ok(result, fn _ -> bump(site) end)
    else
      {:error, reason} -> {:error, reason}
      nil -> {:error, :no_blog}
      other -> other
    end
  end

  def unpublish(actor, note_id) do
    with %HubEntry{} = note <- Hub.get(actor.id, note_id) || {:error, :not_found},
         :ok <- owner_only(actor, note),
         %Post{} = post <- Repo.get_by(Post, hub_entry_id: note.id, user_id: actor.id) do
      post
      |> Post.changeset(%{status: "unpublished"})
      |> Repo.update()
      |> tap_ok(fn _ ->
        site = get_site_for_user(actor.id)
        if site, do: bump(site)
      end)
    else
      nil -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def restore_unpublished(actor, note_id) do
    with %HubEntry{} = note <- Hub.get(actor.id, note_id) || {:error, :not_found},
         :ok <- owner_only(actor, note),
         %Post{status: "unpublished"} = post <-
           Repo.get_by(Post, hub_entry_id: note.id, user_id: actor.id) do
      post
      |> Post.changeset(%{status: "published"})
      |> Repo.update()
      |> tap_ok(fn _ ->
        site = get_site_for_user(actor.id)
        if site, do: bump(site)
      end)
    else
      %Post{} -> {:error, :not_found}
      nil -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def post_for_note(user_id, note_id) do
    Repo.get_by(Post, user_id: user_id, hub_entry_id: note_id)
  end

  def marks_for_user(user_id) do
    Repo.all(
      from p in Post,
        where: p.user_id == ^user_id and p.status == "published" and not is_nil(p.hub_entry_id),
        select: {p.hub_entry_id, p.source_rev}
    )
    |> Map.new()
  end

  def preview(user, note) do
    media = Media.list_for_note(user.id, note.id)
    media_maps = Enum.map(media, &media_map/1)

    %{
      title: public_title(note, media_maps),
      excerpt: Html.excerpt(Html.drop_repeated_title(note.body || "", public_title(note, media_maps)), media_maps),
      cover_token: cover_token(media_maps),
      empty?: String.trim(note.body || "") == "" and media_maps == []
    }
  end

  def unpublish_deleted_note(user_id, note_id) do
    from(p in Post, where: p.user_id == ^user_id and p.hub_entry_id == ^note_id)
    |> Repo.update_all(set: [status: "unpublished", hub_entry_id: nil, updated_at: now()])

    if site = get_site_for_user(user_id), do: bump(site)
    :ok
  end

  def list_posts(site, opts \\ []) do
    page = max(opts[:page] || 1, 1)
    tag = opts[:tag] |> to_string() |> String.trim() |> String.downcase()
    offset = (page - 1) * @page_size

    query =
      from p in Post,
        where: p.blog_site_id == ^site.id and p.status == "published",
        order_by: [desc: p.published_at, desc: p.id]

    query =
      if tag == "" do
        query
      else
        from p in query, where: fragment("lower(?) LIKE ?", p.tags, ^"%#{escape_like(tag)}%")
      end

    posts = Repo.all(from p in query, limit: ^@page_size, offset: ^offset)
    total = Repo.aggregate(query, :count)
    %{posts: posts, page: page, total: total, pages: max(ceil_div(total, @page_size), 1)}
  end

  def list_tags(site) do
    Repo.all(
      from p in Post,
        where: p.blog_site_id == ^site.id and p.status == "published" and p.tags != "",
        select: p.tags
    )
    |> Enum.flat_map(&String.split(&1, ",", trim: true))
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == "" or String.downcase(&1) in ~w(link rss youtube video audio file)))
    |> Enum.uniq_by(&String.downcase/1)
    |> Enum.take(24)
  end

  def neighbors(site, post) do
    newer =
      Repo.one(
        from p in Post,
          where:
            p.blog_site_id == ^site.id and p.status == "published" and
              (p.published_at > ^post.published_at or
                 (p.published_at == ^post.published_at and p.id > ^post.id)),
          order_by: [asc: p.published_at, asc: p.id],
          limit: 1
      )

    older =
      Repo.one(
        from p in Post,
          where:
            p.blog_site_id == ^site.id and p.status == "published" and
              (p.published_at < ^post.published_at or
                 (p.published_at == ^post.published_at and p.id < ^post.id)),
          order_by: [desc: p.published_at, desc: p.id],
          limit: 1
      )

    %{newer: newer, older: older}
  end

  def get_public_post(site, slug) when is_binary(slug) do
    Repo.one(
      from p in Post,
        where: p.blog_site_id == ^site.id and p.slug == ^slug and p.status == "published"
    )
  end

  def get_public_post(_, _), do: nil

  def indexable?(site) do
    Repo.exists?(from p in Post, where: p.blog_site_id == ^site.id and p.status == "published")
  end

  def public_media(token) when is_binary(token) do
    case avatar_file(token) do
      {:ok, _, _} = ok -> ok
      _ -> public_note_media(token)
    end
  end

  def public_media(_), do: {:error, :not_found}

  defp public_note_media(token) do
    media = Media.get_by_token(token)

    cond do
      is_nil(media) ->
        {:error, :not_found}

      match?({:ok, _, _}, avatar_file(token)) ->
        avatar_file(token)

      published_media?(media) ->
        Media.public_bytes(media)

      true ->
        {:error, :not_found}
    end
  end

  def cached_home(site, page, tag) do
    key = {:site, site.id, site.cache_rev, {:home, page, tag}}

    case Cache.get(key) do
      {:ok, value} ->
        value

      :miss ->
        Cache.put(key, %{listing: list_posts(site, page: page, tag: tag), tags: list_tags(site)})
    end
  end

  def set_custom_domain(user, raw) do
    domain = normalize_domain(raw)

    with %Site{} = site <- get_site_for_user(user.id) || {:error, :no_blog},
         :ok <- allowed_domain(domain, site) do
      token = site.domain_token || random_token()

      site
      |> Site.changeset(%{
        custom_domain: domain,
        domain_token: token,
        domain_verified_at: nil,
        domain_status: "pending",
        domain_checked_at: nil
      })
      |> Repo.update()
      |> tap_ok(&bump/1)
    end
  end

  def clear_custom_domain(user) do
    case get_site_for_user(user.id) do
      nil ->
        {:error, :no_blog}

      site ->
        site
        |> Site.changeset(%{
          custom_domain: nil,
          domain_token: nil,
          domain_verified_at: nil,
          domain_status: "none",
          domain_checked_at: nil
        })
        |> Repo.update()
        |> tap_ok(&bump/1)
    end
  end

  def check_custom_domain(user) do
    case get_site_for_user(user.id) do
      %Site{custom_domain: domain, domain_token: token} = site
      when is_binary(domain) and is_binary(token) ->
        txt_name = "_notingen-blog.#{domain}"
        expected = "notingen-blog-verify=#{token}"
        found? = Enum.any?(Dns.txt(txt_name), &String.contains?(&1, expected))
        points? = domain_points_here?(domain, site.handle)
        now = now()

        status =
          cond do
            found? and points? -> "verified"
            found? -> "verified"
            true -> "failed"
          end

        verified_at = if found?, do: site.domain_verified_at || now, else: nil

        site
        |> Site.changeset(%{
          domain_status: if(found?, do: "verified", else: "failed"),
          domain_verified_at: verified_at,
          domain_checked_at: now
        })
        |> Repo.update()
        |> tap_ok(&bump/1)
        |> then(fn result -> {result, %{txt_ok: found?, points_here: points?, status: status}} end)

      _ ->
        {{:error, :no_domain}, %{txt_ok: false, points_here: false, status: "none"}}
    end
  end

  def dns_instructions(%Site{} = site) do
    host = main_host()

    %{
      txt_name: if(site.custom_domain, do: "_notingen-blog.#{site.custom_domain}", else: nil),
      txt_value:
        if(site.domain_token, do: "notingen-blog-verify=#{site.domain_token}", else: nil),
      cname_name: site.custom_domain,
      cname_value: "#{site.handle}.#{host}",
      a_hint: host
    }
  end

  def report(handle, slug, attrs) do
    with %Site{} = site <- get_public_site(handle) || {:error, :not_found},
         :ok <- rate_report(site.id) do
      post = if is_binary(slug) and slug != "", do: get_public_post(site, slug), else: nil

      %Report{}
      |> Report.changeset(%{
        blog_site_id: site.id,
        blog_post_id: post && post.id,
        reason: attrs["reason"] || "other",
        detail: attrs["detail"] || ""
      })
      |> Repo.insert()
    end
  end

  def list_open_reports do
    Repo.all(
      from r in Report,
        where: r.status == "open",
        order_by: [desc: r.inserted_at],
        preload: [:site, :post],
        limit: 100
    )
  end

  def take_down_post(admin, post_id) do
    if Accounts.admin?(admin) do
      case Repo.get(Post, post_id) do
        nil ->
          {:error, :not_found}

        post ->
          post
          |> Post.changeset(%{status: "taken_down"})
          |> Repo.update()
          |> tap_ok(fn updated ->
            if site = Repo.get(Site, updated.blog_site_id), do: bump(site)
          end)
      end
    else
      {:error, :forbidden}
    end
  end

  def suspend_site(admin, site_id) do
    set_site_status(admin, site_id, "suspended")
  end

  def restore_site(admin, site_id) do
    set_site_status(admin, site_id, "active")
  end

  def close_report(admin, report_id) do
    if Accounts.admin?(admin) do
      case Repo.get(Report, report_id) do
        nil -> {:error, :not_found}
        report -> report |> Report.changeset(%{status: "closed"}) |> Repo.update()
      end
    else
      {:error, :forbidden}
    end
  end

  def export(user) do
    site = get_site_for_user(user.id)

    posts =
      if site do
        Repo.all(
          from p in Post, where: p.blog_site_id == ^site.id, order_by: [desc: p.published_at]
        )
      else
        []
      end

    %{
      handle: site && site.handle,
      display_name: site && site.display_name,
      bio: site && site.bio,
      posts:
        Enum.map(posts, fn post ->
          %{
            slug: post.slug,
            title: post.title,
            status: post.status,
            published_at: post.published_at,
            body: EAnyPanel.Blog.Html.public_markdown(post.body_text || ""),
            tags: post.tags
          }
        end)
    }
  end

  def delete_blog(user) do
    case get_site_for_user(user.id) do
      nil ->
        {:error, :no_blog}

      site ->
        Cache.drop_site(site.id)
        Repo.delete(site)
    end
  end

  def assign_held_handle(user_id, raw) when is_integer(user_id) do
    handle = Handle.normalize(raw)

    cond do
      not Handle.held?(handle) ->
        {:error, :not_held}

      true ->
        user = Accounts.get_user(user_id)

        if is_nil(user) do
          {:error, :not_found}
        else
          # Held handles skip the public claim check after the operator names the user id.
          case get_site_for_user(user.id) do
            nil ->
              %Site{user_id: user.id}
              |> Site.changeset(%{
                handle: handle,
                display_name: default_name(user),
                status: "active"
              })
              |> Repo.insert()

            site ->
              site |> Site.changeset(%{handle: handle}) |> Repo.update()
          end
        end
    end
  end

  def subdomains_ready? do
    System.get_env("NOTINGEN_BLOG_SUBDOMAINS") in ["1", "true", "yes"]
  end

  def main_host do
    :e_any_panel
    |> Application.get_env(EAnyPanelWeb.Endpoint, [])
    |> Keyword.get(:url, [])
    |> Keyword.get(:host)
    |> case do
      host when is_binary(host) and host != "" -> String.downcase(host)
      _ -> "notingen.com"
    end
  end

  def canonical_origin do
    scheme =
      :e_any_panel
      |> Application.get_env(EAnyPanelWeb.Endpoint, [])
      |> Keyword.get(:url, [])
      |> Keyword.get(:scheme, "https")

    "#{scheme}://#{main_host()}"
  end

  def canonical_home(site), do: "#{canonical_origin()}/#{site.handle}"
  def canonical_post(site, post), do: "#{canonical_home(site)}/#{post.slug}"

  def public_media_path(site, token, host_mode) do
    case host_mode do
      :subdomain -> "/m/#{token}"
      _ -> "/#{site.handle}/m/#{token}"
    end
  end

  def stale?(post, note) do
    is_struct(note) and (note.rev || 1) != (post.source_rev || 1)
  end

  defp snapshot(site, note, opts) do
    media = Media.list_for_note(note.user_id, note.id)
    media_maps = Enum.map(media, &media_map/1)
    chosen = opts["title"] || opts[:title]

    title =
      if is_binary(chosen) and String.trim(chosen) != "" do
        String.trim(chosen)
      else
        public_title(note, media_maps)
      end

    source = Html.drop_repeated_title(note.body || "", title)
    body = Html.public_markdown(source)
    html = Html.render(source, Enum.map(media_maps, & &1["token"]))
    slug = unique_slug(site, note, title)
    cover = opts["cover_token"] || opts[:cover_token] || cover_token(media_maps)

    %{
      user_id: note.user_id,
      blog_site_id: site.id,
      hub_entry_id: note.id,
      slug: slug,
      title: title,
      excerpt: Html.excerpt(body, media_maps),
      body_html: html,
      body_text: body,
      tags: note.tags || "",
      media: %{"items" => media_maps},
      cover_token: cover,
      layout: layout_for(media_maps, body, note),
      status: "published",
      published_at: now(),
      source_rev: note.rev || 1
    }
  end

  defp media_map(media) do
    %{
      "token" => media.token,
      "kind" => media.kind,
      "content_type" => media.content_type,
      "alt" => media.alt,
      "caption" => media.caption,
      "filename" => media.original_filename
    }
  end

  defp public_title(note, media) do
    title = note.title |> to_string() |> Html.clean_public_title()

    cond do
      title != "" and title != "Untitled" and title != "Başlıksız" -> title
      true -> fallback_title(media)
    end
  end

  defp fallback_title(media) do
    kinds = media |> Enum.map(& &1["kind"]) |> Enum.uniq()

    cond do
      kinds == ["photo"] and length(media) > 1 -> "Galeri"
      kinds == ["photo"] -> "Fotoğraf"
      "video" in kinds -> "Video"
      "audio" in kinds -> "Ses"
      media != [] -> "Dosya"
      true -> "Not"
    end
  end

  defp unique_slug(site, note, title) do
    base =
      title
      |> Handle.normalize()
      |> case do
        "" -> "yazi"
        slug -> String.slice(slug, 0, 60)
      end

    date = Date.utc_today() |> Date.to_iso8601()

    candidate =
      if base in ["fotograf", "video", "galeri", "ses", "dosya", "not", "yazi"],
        do: "#{base}-#{date}",
        else: base

    ensure_slug(site.id, candidate, note.id, 0)
  end

  defp ensure_slug(site_id, base, note_id, attempt) do
    slug = if attempt == 0, do: base, else: "#{base}-#{attempt}"

    taken =
      Repo.one(
        from p in Post,
          where: p.blog_site_id == ^site_id and p.slug == ^slug and p.hub_entry_id != ^note_id,
          select: p.id
      )

    if is_nil(taken), do: slug, else: ensure_slug(site_id, base, note_id, attempt + 1)
  end

  defp layout_for(media, body, note) do
    kinds = media |> Enum.map(& &1["kind"]) |> Enum.uniq()
    text? = String.trim(body || "") != ""
    link? = (is_binary(note.url) and note.url != "") or Regex.match?(~r/https?:\/\//, body || "")

    cond do
      kinds == ["photo"] and length(media) > 1 -> "gallery"
      kinds == ["photo"] and not text? -> "photo"
      kinds == ["video"] and not text? -> "video"
      kinds == ["audio"] and not text? -> "audio"
      kinds == ["file"] and not text? -> "file"
      media == [] and link? and not text? -> "link"
      media == [] -> "text"
      true -> "mixed"
    end
  end

  defp cover_token(media) do
    Enum.find_value(media, fn item -> if item["kind"] == "photo", do: item["token"] end)
  end

  defp publishable(user_id, note) do
    blocks = Content.list_blocks(user_id, note.id)

    cond do
      note.kind not in ["note", "link"] ->
        {:error, :not_publishable}

      Enum.any?(blocks, &(&1.type in ["password", "domain"] or &1.shareable == false)) ->
        {:error, :forbidden_password}

      String.trim(note.body || "") == "" and Media.list_for_note(user_id, note.id) == [] ->
        {:error, :empty}

      true ->
        :ok
    end
  end

  defp owner_only(actor, note) do
    if note.user_id == actor.id, do: :ok, else: {:error, :forbidden}
  end

  defp registered?(%{guest: true}), do: {:error, :guest}
  defp registered?(%{id: id}) when is_integer(id), do: :ok
  defp registered?(_), do: {:error, :forbidden}

  defp claimable_handle(user, raw) do
    case Handle.validate(raw) do
      {:ok, handle} ->
        case Repo.get_by(Site, handle: handle) do
          nil -> {:ok, handle}
          %Site{user_id: id} when id == user.id -> {:ok, handle}
          _ -> {:error, :taken}
        end

      error ->
        error
    end
  end

  defp allowed_domain(nil, _), do: {:error, :invalid_domain}
  defp allowed_domain("", _), do: {:error, :invalid_domain}

  defp allowed_domain(domain, site) do
    host = main_host()

    cond do
      not String.match?(domain, ~r/^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,}$/) ->
        {:error, :invalid_domain}

      domain == host or String.ends_with?(domain, ".#{host}") ->
        {:error, :platform_domain}

      domain in ~w(notingen.com www.notingen.com vault.notingen.com) ->
        {:error, :platform_domain}

      true ->
        case Repo.get_by(Site, custom_domain: domain) do
          nil -> :ok
          %Site{id: id} when id == site.id -> :ok
          _ -> {:error, :taken}
        end
    end
  end

  defp domain_points_here?(domain, handle) do
    target = "#{handle}.#{main_host()}"
    Dns.cname(domain) == target or Dns.resolves?(domain)
  end

  defp published_media?(media) do
    Repo.exists?(
      from p in Post,
        join: s in Site,
        on: s.id == p.blog_site_id,
        where:
          p.hub_entry_id == ^media.hub_entry_id and p.user_id == ^media.user_id and
            p.status == "published" and s.status == "active"
    )
  end

  defp set_site_status(admin, site_id, status) do
    if Accounts.admin?(admin) do
      case Repo.get(Site, site_id) do
        nil ->
          {:error, :not_found}

        site ->
          site
          |> Site.changeset(%{status: status})
          |> Repo.update()
          |> tap_ok(&bump/1)
      end
    else
      {:error, :forbidden}
    end
  end

  defp bump(%Site{} = site) do
    {1, [updated]} =
      from(s in Site, where: s.id == ^site.id, select: s)
      |> Repo.update_all(inc: [cache_rev: 1])

    Cache.drop_site(site.id)
    updated
  end

  defp rate_publish(user_id) do
    case Hammer.check_rate("blog-publish:#{user_id}", @publish_window_ms, @publish_limit) do
      {:allow, _} -> :ok
      {:deny, _} -> {:error, :rate_limited}
    end
  end

  defp rate_report(site_id) do
    case Hammer.check_rate("blog-report:#{site_id}", 3_600_000, 30) do
      {:allow, _} -> :ok
      {:deny, _} -> {:error, :rate_limited}
    end
  end

  defp sanitize_links(text) do
    text
    |> to_string()
    |> String.split(~r/[\n,]+/, trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.match?(&1, ~r/^https:\/\/[^\s]+$/i))
    |> Enum.take(8)
    |> Enum.join("\n")
  end

  def parse_links(nil), do: []

  def parse_links(text) do
    text
    |> String.split("\n", trim: true)
    |> Enum.filter(&String.match?(&1, ~r/^https:\/\//i))
  end

  defp default_name(user), do: Accounts.display_label(user) |> to_string() |> String.slice(0, 80)

  defp normalize_domain(nil), do: nil
  defp normalize_domain(""), do: nil

  defp normalize_domain(domain) do
    domain
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/^https?:\/\//, "")
    |> String.replace(~r/\/.*$/, "")
    |> String.trim_trailing(".")
  end

  defp escape_like(tag) do
    tag
    |> String.replace("\\", "\\\\")
    |> String.replace("%", "\\%")
    |> String.replace("_", "\\_")
  end

  defp ceil_div(0, _), do: 0
  defp ceil_div(total, size), do: div(total + size - 1, size)

  defp random_token, do: :crypto.strong_rand_bytes(12) |> Base.url_encode64(padding: false)
  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp tap_ok({:ok, value} = ok, fun) do
    fun.(value)
    ok
  end

  defp tap_ok(other, _), do: other
end
