defmodule EAnyPanel.LinkPreview do
  @moduledoc """
  Reads a page title and description from Open Graph tags, then from
  `<title>` and the description meta tag.
  """

  def fetch(url) do
    case Application.get_env(:e_any_panel, :link_preview_fun) do
      fun when is_function(fun, 1) -> fun.(url)
      _ -> do_fetch(url)
    end
  end

  def parse(html) when is_binary(html) do
    %{
      title: clean(meta_property(html, "og:title") || title_tag(html)),
      description: clean(meta_property(html, "og:description") || meta_name(html, "description"))
    }
  end

  defp do_fetch(url) do
    with {:ok, body} <- EAnyPanel.HttpClient.get_public(url) do
      parsed = parse(body)

      if parsed.title || parsed.description do
        {:ok, Map.put(parsed, :url, url)}
      else
        {:error, :no_metadata}
      end
    end
  end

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
