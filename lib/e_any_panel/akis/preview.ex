defmodule EAnyPanel.Akis.Preview do
  @moduledoc """
  Safe metadata for a pinned URL. Tries oEmbed for known hosts, then OpenGraph.
  Falls back to the host name when a site blocks scraping.
  """

  alias EAnyPanel.{HttpGuard, LinkPreview}

  @timeout 5_000

  def fetch(url) when is_binary(url) do
    with {:ok, safe} <- HttpGuard.validate_url(url) do
      meta = oembed(safe) || LinkPreview.card(safe)
      {:ok, normalize(safe, meta)}
    else
      _ -> {:error, :blocked_url}
    end
  end

  def fetch(_), do: {:error, :invalid_url}

  defp oembed(url) do
    case oembed_endpoint(url) do
      nil ->
        nil

      endpoint ->
        case get_body(endpoint) do
          {:ok, body} ->
            case Jason.decode(body) do
              {:ok, map} when is_map(map) ->
                %{
                  title: map["title"],
                  description: map["author_name"] || map["provider_name"],
                  image_url: map["thumbnail_url"],
                  domain: LinkPreview.domain(url),
                  favicon_url: nil,
                  status: "ok"
                }

              _ ->
                nil
            end

          _ ->
            nil
        end
    end
  end

  defp oembed_endpoint(url) do
    host = LinkPreview.domain(url) || ""

    cond do
      host in ["youtube.com", "www.youtube.com", "m.youtube.com", "youtu.be"] ->
        "https://www.youtube.com/oembed?format=json&url=" <> URI.encode_www_form(url)

      String.ends_with?(host, "tiktok.com") ->
        "https://www.tiktok.com/oembed?url=" <> URI.encode_www_form(url)

      host in ["vimeo.com", "www.vimeo.com"] ->
        "https://vimeo.com/api/oembed.json?url=" <> URI.encode_www_form(url)

      true ->
        nil
    end
  end

  defp get_body(url) do
    case Application.get_env(:e_any_panel, :akis_http_fun) do
      fun when is_function(fun, 1) ->
        fun.(url)

      _ ->
        task = Task.async(fn -> EAnyPanel.HttpClient.get_public(url) end)

        case Task.yield(task, @timeout) || Task.shutdown(task, :brutal_kill) do
          {:ok, result} -> result
          nil -> {:error, :timeout}
        end
    end
  end

  defp normalize(url, meta) when is_map(meta) do
    title = present(meta[:title] || meta["title"]) || LinkPreview.domain(url) || url
    domain = meta[:domain] || meta["domain"] || LinkPreview.domain(url)

    %{
      url: url,
      title: String.slice(to_string(title), 0, 250),
      description: present(meta[:description] || meta["description"]),
      image_url: present(meta[:image_url] || meta["image_url"]),
      domain: domain,
      favicon_url: present(meta[:favicon_url] || meta["favicon_url"]),
      status: meta[:status] || meta["status"] || "ok"
    }
  end

  defp present(nil), do: nil
  defp present(""), do: nil
  defp present(value) when is_binary(value), do: String.trim(value)
  defp present(value), do: value
end
