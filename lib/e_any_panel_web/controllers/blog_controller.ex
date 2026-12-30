defmodule EAnyPanelWeb.BlogController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Blog
  alias EAnyPanel.Blog.Handle

  def home(conn, params) do
    conn = prefer_turkish(conn)

    with {:ok, site} <- fetch_site(conn, params) do
      page = parse_page(params["page"])
      tag = params["tag"]
      cached = Blog.cached_home(site, page, tag)

      if text_request?(conn) do
        send_plain(conn, site, Blog.Plain.home(site, cached.listing, plain_opts(conn)))
      else
        mode = host_mode(conn)

        conn
        |> put_public_headers(site)
        |> assign(:page_title, site.display_name)
        |> assign(:page_description, site.bio)
        |> render(:home,
          site: site,
          listing: cached.listing,
          tags: cached.tags,
          tag: tag,
          mode: mode,
          canonical: Blog.canonical_home(site),
          indexable: Blog.indexable?(site)
        )
      end
    else
      _ -> not_found(conn)
    end
  end

  def show(conn, %{"post_slug" => slug} = params) do
    {slug, format} = split_file(slug)
    conn = if format, do: assign(conn, :plain_format, format), else: conn
    params = Map.put(params, "post_slug", slug)

    conn = prefer_turkish(conn)

    with {:ok, site} <- fetch_site(conn, params),
         %{} = post <- Blog.get_public_post(site, slug) do
      if text_request?(conn) do
        send_plain(conn, site, Blog.Plain.post(site, post, plain_opts(conn)))
      else
        mode = host_mode(conn)

        conn
        |> put_public_headers(site)
        |> assign(:page_title, EAnyPanel.Blog.Html.clean_public_title(post.title))
        |> assign(:page_description, EAnyPanel.Blog.Html.excerpt(post.excerpt || "", []))
        |> render(:show,
          site: site,
          post: post,
          mode: mode,
          canonical: Blog.canonical_post(site, post),
          neighbors: Blog.neighbors(site, post),
          indexable: true
        )
      end
    else
      _ -> not_found(conn)
    end
  end

  def rss(conn, params) do
    with {:ok, site} <- fetch_site(conn, params) do
      listing = Blog.list_posts(site, page: 1)

      conn
      |> put_public_headers(site)
      |> put_resp_content_type("application/rss+xml")
      |> send_resp(200, rss_xml(site, listing.posts))
    else
      _ -> not_found(conn)
    end
  end

  def media(conn, %{"token" => token} = params) do
    with {:ok, site} <- fetch_site(conn, params),
         {:ok, path, type} <- Blog.public_media(token),
         true <- media_belongs?(site, token) do
      serve_media(conn, path, Blog.Media.safe_content_type(type))
    else
      _ ->
        conn
        |> put_resp_header("cache-control", "no-store")
        |> send_resp(404, "Not Found")
    end
  end

  def report_form(conn, params) do
    with {:ok, site} <- fetch_site(conn, params) do
      conn
      |> put_resp_header("cache-control", "no-store")
      |> render(:report, site: site, slug: params["post_slug"], mode: host_mode(conn))
    else
      _ -> not_found(conn)
    end
  end

  def report(conn, params) do
    handle = params["handle"] || (conn.assigns[:blog_site] && conn.assigns.blog_site.handle)

    case Blog.report(handle, params["post_slug"], params) do
      {:ok, _} ->
        conn
        |> put_flash(:info, "Bildirim alındı.")
        |> redirect(to: report_back(conn, handle))

      _ ->
        conn
        |> put_flash(:error, "Bildirim gönderilemedi.")
        |> redirect(to: report_back(conn, handle))
    end
  end

  defp fetch_site(conn, params) do
    handle = params["handle"] || (conn.assigns[:blog_site] && conn.assigns.blog_site.handle)

    cond do
      not is_binary(handle) ->
        {:error, :not_found}

      Handle.normalize(handle) != handle and Handle.normalize(handle) == "" ->
        {:error, :not_found}

      site = Blog.get_public_site(handle) ->
        if conn.assigns[:blog_site] && conn.assigns.blog_site.id != site.id do
          {:error, :not_found}
        else
          {:ok, site}
        end

      true ->
        {:error, :not_found}
    end
  end

  defp media_belongs?(site, token) do
    case EAnyPanel.Blog.Media.get_by_token(token) do
      %{user_id: user_id} ->
        user_id == site.user_id

      _ ->
        site.avatar_token == token
    end
  end

  defp serve_media(conn, path, type) do
    size = File.stat!(path).size

    disposition =
      if String.starts_with?(type, "image/") or String.starts_with?(type, "video/") or
           String.starts_with?(type, "audio/"),
         do: "inline",
         else: "attachment"

    conn =
      conn
      |> put_resp_header("cache-control", "no-cache, must-revalidate")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_header("accept-ranges", "bytes")
      |> put_resp_header("content-disposition", disposition)
      |> put_resp_header("content-type", type)

    case get_req_header(conn, "range") do
      ["bytes=" <> spec] ->
        case parse_range(spec, size) do
          {:ok, first, last} ->
            length = last - first + 1

            conn
            |> put_resp_header("content-range", "bytes #{first}-#{last}/#{size}")
            |> send_file(206, path, first, length)

          :error ->
            conn
            |> put_resp_header("content-range", "bytes */#{size}")
            |> send_resp(416, "")
        end

      _ ->
        send_file(conn, 200, path)
    end
  end

  defp parse_range(spec, size) do
    case String.split(spec, "-", parts: 2) do
      [start_s, ""] ->
        with {first, ""} <- Integer.parse(start_s), true <- first >= 0 and first < size do
          {:ok, first, size - 1}
        else
          _ -> :error
        end

      [start_s, end_s] ->
        with {first, ""} <- Integer.parse(start_s),
             {last, ""} <- Integer.parse(end_s),
             true <- first >= 0 and last >= first and first < size do
          {:ok, first, min(last, size - 1)}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  defp put_public_headers(conn, site) do
    robots = if Blog.indexable?(site), do: "index,follow", else: "noindex,nofollow"

    conn
    |> put_resp_header("cache-control", "no-cache, must-revalidate")
    |> put_resp_header("x-robots-tag", robots)
    |> put_root_layout(false)
    |> put_layout(false)
  end

  defp rss_xml(site, posts) do
    items =
      Enum.map_join(posts, "\n", fn post ->
        link = Blog.canonical_post(site, post)

        """
        <item>
          <title>#{xml(EAnyPanel.Blog.Html.clean_public_title(post.title))}</title>
          <link>#{xml(link)}</link>
          <guid>#{xml(link)}</guid>
          <pubDate>#{rfc822(post.published_at)}</pubDate>
          <description>#{xml(EAnyPanel.Blog.Html.excerpt(post.excerpt || "", []))}</description>
        </item>
        """
      end)

    """
    <?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0">
      <channel>
        <title>#{xml(site.display_name)}</title>
        <link>#{xml(Blog.canonical_home(site))}</link>
        <description>#{xml(site.bio)}</description>
        #{items}
      </channel>
    </rss>
    """
  end

  defp xml(text) do
    text
    |> to_string()
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
  end

  defp rfc822(%DateTime{} = dt), do: Calendar.strftime(dt, "%a, %d %b %Y %H:%M:%S GMT")
  defp rfc822(_), do: ""

  defp prefer_turkish(conn) do
    locale =
      case conn.params["lang"] || conn.params["locale"] do
        "en" -> "en"
        "tr" -> "tr"
        _ -> "tr"
      end

    Gettext.put_locale(EAnyPanelWeb.Gettext, locale)
    assign(conn, :locale, locale)
  end

  defp host_mode(conn), do: conn.assigns[:blog_host_mode] || :path

  defp parse_page(nil), do: 1

  defp parse_page(value) do
    case Integer.parse(to_string(value)) do
      {n, ""} when n > 0 -> n
      _ -> 1
    end
  end

  defp report_back(conn, handle) do
    if conn.assigns[:blog_host_mode] == :subdomain, do: "/", else: "/#{handle}"
  end

  defp text_request?(conn) do
    conn.assigns[:plain_format] in [:text, :markdown] or accept_plain?(conn)
  end

  defp accept_plain?(conn) do
    accept =
      conn
      |> get_req_header("accept")
      |> List.first()
      |> to_string()
      |> String.downcase()

    html? = String.contains?(accept, "text/html")
    plain? = String.contains?(accept, "text/plain") or String.contains?(accept, "text/markdown")
    accept != "" and plain? and not html?
  end

  defp plain_opts(conn) do
    format = conn.assigns[:plain_format] || accept_format(conn)
    [format: format, origin: Blog.canonical_origin()]
  end

  defp accept_format(conn) do
    accept = conn |> get_req_header("accept") |> List.first() |> to_string() |> String.downcase()
    if String.contains?(accept, "text/markdown"), do: :markdown, else: :text
  end

  defp split_file(name) do
    cond do
      String.ends_with?(name, ".md") -> {String.replace_suffix(name, ".md", ""), :markdown}
      String.ends_with?(name, ".txt") -> {String.replace_suffix(name, ".txt", ""), :text}
      true -> {name, nil}
    end
  end

  defp send_plain(conn, site, body) do
    type =
      if (conn.assigns[:plain_format] || accept_format(conn)) == :markdown,
        do: "text/markdown",
        else: "text/plain"

    conn
    |> put_public_headers(site)
    |> put_resp_content_type(type)
    |> send_resp(200, body)
  end

  defp not_found(conn) do
    conn
    |> put_resp_header("cache-control", "no-store")
    |> put_status(404)
    |> text("Not Found")
  end
end
