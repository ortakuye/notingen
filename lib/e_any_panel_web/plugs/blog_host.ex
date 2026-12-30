defmodule EAnyPanelWeb.Plugs.BlogHost do
  @moduledoc """
  Routes blog subdomains and verified custom domains.

  Blog hosts never serve the panel, login or APIs. Custom domains issue a
  temporary redirect to the canonical path URL. The redirect target is built
  from the stored handle, never from request input.
  """

  import Plug.Conn

  alias EAnyPanel.Blog
  alias EAnyPanel.Blog.Handle
  alias EAnyPanel.Tenants

  @static_prefixes ~w(assets fonts images favicon.ico robots.txt)

  def init(opts), do: opts

  def call(conn, _opts) do
    host = conn.host |> to_string() |> String.downcase()

    cond do
      platform?(host) ->
        conn

      site = Blog.get_site_by_domain(host) ->
        redirect_custom(conn, site)

      handle = blog_subdomain(host) ->
        serve_subdomain(conn, handle)

      unknown_notingen_subdomain?(host) ->
        conn |> send_resp(404, "Not Found") |> halt()

      true ->
        conn
    end
  end

  defp serve_subdomain(conn, handle) do
    case Blog.get_public_site(handle) do
      nil ->
        conn |> send_resp(404, "Not Found") |> halt()

      site ->
        conn
        |> assign(:blog_site, site)
        |> assign(:blog_host_mode, :subdomain)
        |> rewrite_or_reject(site)
    end
  end

  defp rewrite_or_reject(conn, site) do
    path = conn.request_path || "/"

    cond do
      static?(path) ->
        conn

      path in ["/", ""] ->
        rewrite(conn, "/#{site.handle}")

      path in ["/index.txt", "/index.md"] ->
        rewrite(conn, "/#{site.handle}#{Path.extname(path)}")

      path == "/rss.xml" ->
        rewrite(conn, "/#{site.handle}/rss.xml")

      path == "/report" ->
        rewrite(conn, "/#{site.handle}/report")

      String.starts_with?(path, "/m/") ->
        rewrite(conn, "/#{site.handle}" <> path)

      panel_path?(path) ->
        conn |> send_resp(404, "Not Found") |> halt()

      slug_path?(path) ->
        rewrite(conn, "/#{site.handle}" <> path)

      true ->
        conn |> send_resp(404, "Not Found") |> halt()
    end
  end

  defp redirect_custom(conn, site) do
    path = safe_path(conn.request_path || "/")
    target = Blog.canonical_home(site) <> path

    conn
    |> put_resp_header("cache-control", "no-store")
    |> Phoenix.Controller.redirect(external: target)
    |> halt()
  end

  defp safe_path("/"), do: ""

  defp safe_path(path) when is_binary(path) do
    if String.starts_with?(path, "/") and not String.starts_with?(path, "//") and
         not String.contains?(path, "\\") and not String.contains?(path, "..") do
      cleaned =
        path
        |> String.split("/", trim: true)
        |> Enum.filter(&safe_segment?/1)
        |> Enum.join("/")

      if cleaned == "", do: "", else: "/" <> cleaned
    else
      ""
    end
  end

  defp safe_segment?(segment) do
    String.match?(segment, ~r/^[A-Za-z0-9._-]+$/)
  end

  defp rewrite(conn, path) do
    %{conn | request_path: path, path_info: String.split(path, "/", trim: true)}
  end

  defp static?(path) do
    Enum.any?(@static_prefixes, fn prefix ->
      path == "/" <> prefix or String.starts_with?(path, "/" <> prefix <> "/") or
        path == "/" <> prefix
    end) or path in ["/favicon.ico", "/robots.txt", "/manifest.webmanifest"]
  end

  defp panel_path?(path) do
    Enum.any?(
      ~w(/admin /login /register /session /logout /api /mcp /auth /live /users /locale),
      &String.starts_with?(path, &1)
    )
  end

  defp slug_path?(path) do
    case String.split(path, "/", trim: true) do
      [slug] ->
        bare = String.replace(slug, ~r/\.(txt|md)$/, "")
        Handle.valid?(Handle.normalize(bare)) or String.match?(bare, ~r/^[a-z0-9-]{1,80}$/)

      _ ->
        false
    end
  end

  defp blog_subdomain(host) do
    main = Blog.main_host()

    case String.split(host, ".") do
      [slug, rest] when rest == main ->
        if Handle.normalize(slug) == slug and slug not in Handle.reserved(), do: slug, else: nil

      _parts ->
        suffix = "." <> main

        if String.ends_with?(host, suffix) do
          slug = String.replace_suffix(host, suffix, "")

          if slug != "" and not String.contains?(slug, ".") and slug not in Handle.reserved() do
            slug
          end
        end
    end
  end

  defp unknown_notingen_subdomain?(host) do
    main = Blog.main_host()
    String.ends_with?(host, "." <> main) and host != main
  end

  defp platform?(host) do
    Tenants.platform_host?(host) or host in extra_platform_hosts()
  end

  defp extra_platform_hosts do
    :e_any_panel
    |> Application.get_env(:blog_platform_hosts, [])
    |> List.wrap()
    |> Enum.map(&String.downcase(to_string(&1)))
  end
end
