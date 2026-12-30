defmodule EAnyPanel.Akis.Rss do
  @moduledoc """
  RSS 2.0 and Atom parser. Returns a feed title plus entry maps.
  Broken XML yields a clean error instead of raising.
  """

  def parse(xml) when is_binary(xml) do
    xml = String.trim(xml)

    cond do
      xml == "" ->
        {:error, :empty}

      String.contains?(xml, "<rss") or String.contains?(xml, "<channel") ->
        parse_rss(xml)

      String.contains?(xml, "<feed") ->
        parse_atom(xml)

      true ->
        {:error, :unknown_format}
    end
  rescue
    _ -> {:error, :parse_failed}
  end

  def parse(_), do: {:error, :invalid}

  defp parse_rss(xml) do
    title = first_text(xml, "title") || ""
    items = blocks(xml, "item") |> Enum.map(&rss_item/1) |> Enum.reject(&is_nil/1)
    {:ok, %{title: clip(title, 250), items: items}}
  end

  defp parse_atom(xml) do
    title = first_text(xml, "title") || ""
    items = blocks(xml, "entry") |> Enum.map(&atom_item/1) |> Enum.reject(&is_nil/1)
    {:ok, %{title: clip(title, 250), items: items}}
  end

  defp rss_item(block) do
    title = first_text(block, "title") || first_text(block, "link") || "Başlıksız"
    link = first_text(block, "link") || guid_link(block)
    guid = first_text(block, "guid") || link || title

    body =
      strip_html(first_raw(block, "description") || first_raw(block, "content:encoded") || "")

    published_at = parse_time(first_text(block, "pubDate") || first_text(block, "dc:date"))

    if blank?(title) and blank?(link) do
      nil
    else
      %{
        guid: clip(guid, 500),
        url: clip_url(link),
        title: clip(title, 250),
        body: clip(body, 2000),
        published_at: published_at
      }
    end
  end

  defp atom_item(block) do
    title = first_text(block, "title") || "Başlıksız"
    link = atom_link(block)
    guid = first_text(block, "id") || link || title
    body = strip_html(first_raw(block, "summary") || first_raw(block, "content") || "")
    published_at = parse_time(first_text(block, "updated") || first_text(block, "published"))

    if blank?(title) and blank?(link) do
      nil
    else
      %{
        guid: clip(guid, 500),
        url: clip_url(link),
        title: clip(title, 250),
        body: clip(body, 2000),
        published_at: published_at
      }
    end
  end

  defp atom_link(block) do
    cond do
      match = Regex.run(~r/<link[^>]*rel=["']alternate["'][^>]*href=["']([^"']+)["']/i, block) ->
        Enum.at(match, 1)

      match = Regex.run(~r/<link[^>]*href=["']([^"']+)["'][^>]*\/?>/i, block) ->
        Enum.at(match, 1)

      true ->
        first_text(block, "link")
    end
  end

  defp guid_link(block) do
    guid = first_text(block, "guid")

    if is_binary(guid) and String.starts_with?(guid, "http") do
      guid
    else
      nil
    end
  end

  defp blocks(xml, tag) do
    Regex.scan(~r/<#{tag}\b[^>]*>(.*?)<\/#{tag}>/is, xml)
    |> Enum.map(fn [_, inner] -> inner end)
  end

  defp first_text(xml, tag) do
    case first_raw(xml, tag) do
      nil -> nil
      raw -> raw |> strip_html() |> decode() |> String.trim() |> empty_to_nil()
    end
  end

  defp first_raw(xml, tag) do
    escaped = Regex.escape(tag)

    case Regex.run(~r/<#{escaped}\b[^>]*>(.*?)<\/#{escaped}>/is, xml) do
      [_, inner] -> inner
      _ -> nil
    end
  end

  defp strip_html(text) when is_binary(text) do
    text
    |> String.replace(~r/<!\[CDATA\[(.*?)\]\]>/s, "\\1")
    |> String.replace(~r/<[^>]+>/, " ")
    |> decode()
    |> decode()
    |> String.replace(~r/<[^>]+>/, " ")
    |> String.replace(~r/\s+/u, " ")
    |> String.trim()
  end

  defp strip_html(_), do: ""

  defp decode(text) do
    text
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&#39;", "'")
    |> String.replace("&apos;", "'")
    |> String.replace("&amp;", "&")
    |> String.replace("&nbsp;", " ")
    |> decode_numeric()
  end

  defp decode_numeric(text) do
    text
    |> then(fn value ->
      Regex.replace(~r/&#(\d+);/, value, fn _, digits ->
        case Integer.parse(digits) do
          {code, ""} when code in 32..0x10FFFF -> <<code::utf8>>
          _ -> " "
        end
      end)
    end)
    |> then(fn value ->
      Regex.replace(~r/&#x([0-9A-Fa-f]+);/, value, fn _, digits ->
        case Integer.parse(digits, 16) do
          {code, ""} when code in 32..0x10FFFF -> <<code::utf8>>
          _ -> " "
        end
      end)
    end)
  end

  defp parse_time(nil), do: nil

  defp parse_time(text) when is_binary(text) do
    text = String.trim(text)

    cond do
      match?({:ok, _, _}, DateTime.from_iso8601(text)) ->
        {:ok, dt, _} = DateTime.from_iso8601(text)
        DateTime.truncate(dt, :second)

      true ->
        parse_rfc822(text)
    end
  end

  defp parse_rfc822(text) do
    months = %{
      "jan" => 1,
      "feb" => 2,
      "mar" => 3,
      "apr" => 4,
      "may" => 5,
      "jun" => 6,
      "jul" => 7,
      "aug" => 8,
      "sep" => 9,
      "oct" => 10,
      "nov" => 11,
      "dec" => 12
    }

    case Regex.run(
           ~r/(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2})(?::(\d{2}))?/,
           text
         ) do
      [_, day, mon, year, hour, min | rest] ->
        sec =
          case rest do
            [s | _] when is_binary(s) and s != "" -> String.to_integer(s)
            _ -> 0
          end

        month = Map.get(months, String.downcase(mon))

        if month do
          case NaiveDateTime.new(
                 String.to_integer(year),
                 month,
                 String.to_integer(day),
                 String.to_integer(hour),
                 String.to_integer(min),
                 sec
               ) do
            {:ok, naive} -> DateTime.from_naive!(naive, "Etc/UTC")
            _ -> nil
          end
        else
          nil
        end

      _ ->
        nil
    end
  end

  defp clip(nil, _), do: ""
  defp clip(text, max), do: text |> to_string() |> String.slice(0, max)

  defp clip_url(nil), do: nil

  defp clip_url(url) do
    url = String.trim(url)
    if String.match?(url, ~r/^https?:\/\//i), do: String.slice(url, 0, 2000), else: nil
  end

  defp blank?(nil), do: true
  defp blank?(""), do: true
  defp blank?(_), do: false

  defp empty_to_nil(""), do: nil
  defp empty_to_nil(value), do: value
end
