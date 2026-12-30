defmodule EAnyPanel.LinkPreview do
  @moduledoc """
  Safe public metadata fetch for link cards (title, description, og:image, favicon).

  Never sends credentials. Blocks private IPs via `HttpGuard`. Results are cached
  in `link_previews` with a TTL. Timeouts stay short so the UI never waits long.
  """

  alias EAnyPanel.Repo
  alias EAnyPanel.LinkPreview.Preview

  @ttl_seconds 86_400
  @receive_timeout 5_000

  def fetch(url) when is_binary(url), do: cached(url)

  def cached(url) when is_binary(url) do
    case Application.get_env(:e_any_panel, :link_preview_fun) do
      fun when is_function(fun, 1) ->
        fun.(url)

      _ ->
        do_cached(url)
    end
  end

  def cached(_), do: {:error, :invalid_url}

  def card(url) when is_binary(url) do
    case cached(url) do
      {:ok, meta} -> meta
      _ -> fallback_card(url)
    end
  rescue
    _ -> fallback_card(url)
  end

  def card(_), do: fallback_card("")

  def cards_from_text(text) when is_binary(text) do
    text
    |> extract_urls()
    |> Enum.map(&card/1)
  end

  def cards_from_text(_), do: []

  def extract_urls(text) when is_binary(text) do
    Regex.scan(~r/https?:\/\/[^\s\)\]\>\"\']+/i, text)
    |> Enum.map(fn [url | _] -> String.trim_trailing(url, ".") end)
    |> Enum.uniq()
    |> Enum.take(40)
  end

  def extract_urls(_), do: []

  def parse(html) when is_binary(html) do
    url_hint = nil

    %{
      title: clean(meta_property(html, "og:title") || title_tag(html)),
      description: clean(meta_property(html, "og:description") || meta_name(html, "description")),
      image_url:
        clean_url(meta_property(html, "og:image") || meta_property(html, "twitter:image")),
      favicon_url: favicon_from_html(html, url_hint)
    }
  end

  def domain(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> String.downcase(host)
      _ -> nil
    end
  end

  def domain(_), do: nil

  def initial(title_or_domain) when is_binary(title_or_domain) do
    first_letter(title_or_domain) || "?"
  end

  def initial(_), do: "?"

  @doc """
  Prefer human title for the tile letter. Never use a digit from an IP/host.
  """
  def initial_for_card(title, domain \\ nil, url \\ nil) do
    first_letter(title) || first_letter(non_ip_host(domain)) ||
      first_letter(non_ip_host(domain(url))) ||
      "?"
  end

  def accent_color(seed) when is_binary(seed) do
    hues = [262, 280, 200, 160, 30, 340, 145, 20]
    hue = Enum.at(hues, :erlang.phash2(String.downcase(String.trim(seed)), length(hues)))
    "oklch(45% 0.14 #{hue})"
  end

  def accent_color(_), do: "oklch(45% 0.14 262)"

  @doc "Stable accent from title first, then domain/url — not from raw IP alone."
  def accent_for_card(title, domain \\ nil, url \\ nil) do
    seed =
      cond do
        is_binary(title) and String.trim(title) != "" -> String.trim(title)
        is_binary(domain) and not ip_like?(domain) -> domain
        is_binary(url) -> url
        true -> domain || url || "link"
      end

    accent_color(seed)
  end

  defp first_letter(nil), do: nil

  defp first_letter(text) when is_binary(text) do
    trimmed = String.trim(text)

    cond do
      trimmed == "" ->
        nil

      ip_like?(trimmed) ->
        nil

      true ->
        # Skip leading non-letters (e.g. "(ops)") then take first grapheme.
        case Regex.run(~r/([\p{L}\p{N}])/u, trimmed) do
          [_, c] ->
            if Regex.match?(~r/^\d+$/u, c), do: nil, else: String.upcase(c)

          _ ->
            nil
        end
    end
  end

  defp first_letter(_), do: nil

  defp non_ip_host(nil), do: nil

  defp non_ip_host(host) when is_binary(host) do
    if ip_like?(host), do: nil, else: host
  end

  defp non_ip_host(_), do: nil

  defp ip_like?(value) when is_binary(value) do
    host = value |> String.trim() |> String.downcase()

    Regex.match?(~r/^(\d{1,3}\.){3}\d{1,3}$/, host) or
      Regex.match?(~r/^\[?[0-9a-f:]+\]?$/i, host)
  end

  defp ip_like?(_), do: false

  defp do_cached(url) do
    hash = hash_url(url)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case Repo.get_by(Preview, url_hash: hash) do
      %Preview{} = row when not is_nil(row.fetched_at) ->
        if DateTime.diff(now, row.fetched_at, :second) < @ttl_seconds do
          {:ok, to_meta(row)}
        else
          refresh(url, hash, row)
        end

      %Preview{} = row ->
        refresh(url, hash, row)

      nil ->
        refresh(url, hash, nil)
    end
  end

  defp refresh(url, hash, existing) do
    meta =
      case do_fetch(url) do
        {:ok, parsed} ->
          Map.merge(parsed, %{
            url: url,
            domain: domain(url),
            status: "ok",
            favicon_url: parsed[:favicon_url] || default_favicon(url)
          })

        {:error, _} ->
          fallback_card(url) |> Map.put(:status, "error")
      end

    attrs = %{
      url: url,
      url_hash: hash,
      domain: meta.domain,
      title: meta[:title],
      description: meta[:description],
      image_url: meta[:image_url],
      favicon_url: meta[:favicon_url],
      status: meta[:status] || "ok",
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    result =
      case existing do
        nil ->
          %Preview{}
          |> Preview.changeset(attrs)
          |> Repo.insert(
            on_conflict: {:replace_all_except, [:id, :inserted_at]},
            conflict_target: :url_hash
          )

        row ->
          row
          |> Preview.changeset(attrs)
          |> Repo.update()
      end

    case result do
      {:ok, row} -> {:ok, to_meta(row)}
      _ -> {:ok, meta}
    end
  end

  defp do_fetch(url) do
    with {:ok, body} <- get_html(url) do
      parsed = parse(body)
      parsed = Map.put(parsed, :favicon_url, parsed.favicon_url || default_favicon(url))

      if parsed.title || parsed.description || parsed.image_url do
        {:ok, Map.put(parsed, :url, url)}
      else
        {:error, :no_metadata}
      end
    end
  end

  defp get_html(url) do
    # Prefer HttpClient (SSRF-safe). Bound wait with Task for hard timeout.
    task = Task.async(fn -> EAnyPanel.HttpClient.get_public(url) end)

    case Task.yield(task, @receive_timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} -> result
      nil -> {:error, :timeout}
    end
  end

  defp to_meta(%Preview{} = row) do
    title = row.title || row.domain || row.url
    domain = row.domain || domain(row.url)

    %{
      url: row.url,
      domain: domain,
      title: title,
      description: row.description,
      image_url: row.image_url,
      favicon_url: row.favicon_url || default_favicon(row.url),
      status: row.status || "ok",
      initial: initial_for_card(title, domain, row.url),
      accent: accent_for_card(title, domain, row.url)
    }
  end

  defp fallback_card(url) do
    host = domain(url) || "link"
    title = host

    %{
      url: url,
      domain: host,
      title: title,
      description: nil,
      image_url: nil,
      favicon_url: default_favicon(url),
      status: "fallback",
      initial: initial_for_card(title, host, url),
      accent: accent_for_card(title, host, url)
    }
  end

  defp default_favicon(url) do
    case domain(url) do
      nil -> nil
      host -> "https://www.google.com/s2/favicons?domain=#{host}&sz=64"
    end
  end

  defp favicon_from_html(html, _base) do
    patterns = [
      ~r/<link[^>]+rel=["'](?:shortcut )?icon["'][^>]+href=["']([^"']+)["']/i,
      ~r/<link[^>]+href=["']([^"']+)["'][^>]+rel=["'](?:shortcut )?icon["']/i
    ]

    Enum.find_value(patterns, fn pattern ->
      case Regex.run(pattern, html) do
        [_, href] -> clean_url(href)
        _ -> nil
      end
    end)
  end

  defp hash_url(url), do: :crypto.hash(:sha256, url) |> Base.encode16(case: :lower)

  defp meta_property(html, property), do: meta(html, "property", property)
  defp meta_name(html, name), do: meta(html, "name", name)

  defp meta(html, attr, value) do
    escaped = Regex.escape(value)

    patterns = [
      ~r/<meta[^>]+#{attr}=["']#{escaped}["'][^>]+content=["']([^"']*)["']/i,
      ~r/<meta[^>]+content=["']([^"']*)["'][^>]+#{attr}=["']#{escaped}["']/i
    ]

    Enum.find_value(patterns, fn pattern ->
      case Regex.run(pattern, html) do
        [_, content] -> content
        _ -> nil
      end
    end)
  end

  defp title_tag(html) do
    case Regex.run(~r/<title[^>]*>(.*?)<\/title>/is, html) do
      [_, title] -> title
      _ -> nil
    end
  end

  defp clean(nil), do: nil

  defp clean(text) do
    text
    |> decode()
    |> String.replace(~r/\s+/u, " ")
    |> String.trim()
    |> case do
      "" -> nil
      value -> String.slice(value, 0, 300)
    end
  end

  defp clean_url(nil), do: nil

  defp clean_url(url) do
    url
    |> String.trim()
    |> case do
      "" -> nil
      "http" <> _ = u -> u
      "//" <> rest -> "https://" <> rest
      other -> other
    end
  end

  defp decode(text) do
    text
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&#39;", "'")
    |> String.replace("&apos;", "'")
    |> String.replace("&amp;", "&")
  end
end
