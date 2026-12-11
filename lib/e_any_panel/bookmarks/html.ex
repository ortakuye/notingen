defmodule EAnyPanel.Bookmarks.Html do
  @moduledoc """
  Netscape Bookmark File parser and writer (browser HTML import/export).
  """

  def parse(html) when is_binary(html) do
    html
    |> String.replace(~r/\r\n?/, "\n")
    |> tokens()
    |> consume(%{folders: [], pending_folder: nil, acc: []})
    |> Map.fetch!(:acc)
    |> Enum.reverse()
  end

  def parse(_), do: []

  def dump(bookmarks) do
    groups = Enum.group_by(bookmarks, fn bookmark -> blank(bookmark.folder) end)

    body =
      groups
      |> Enum.sort_by(fn {folder, _} -> folder end)
      |> Enum.map_join("\n", fn {folder, items} ->
        links = Enum.map_join(items, "\n", &link/1)

        if folder == "" do
          links
        else
          "<DT><H3>#{esc(folder)}</H3>\n<DL><p>\n#{links}\n</DL><p>"
        end
      end)

    """
    <!DOCTYPE NETSCAPE-Bookmark-file-1>
    <META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">
    <TITLE>Yer imleri</TITLE>
    <H1>Yer imleri</H1>
    <DL><p>
    #{body}
    </DL><p>
    """
  end

  defp tokens(html) do
    Regex.scan(
      ~r{</DL>|<DL\b[^>]*>|<H3\b[^>]*>(.*?)</H3>|<A\b([^>]*)>(.*?)</A>|<DD>([^<]*)}is,
      html
    )
  end

  defp consume([], state), do: state

  defp consume([[token | captures] | rest], state) do
    state =
      cond do
        String.match?(token, ~r/^<DL/i) ->
          if state.pending_folder do
            %{state | folders: [state.pending_folder | state.folders], pending_folder: nil}
          else
            state
          end

        String.match?(token, ~r/^<\/DL/i) ->
          %{state | folders: pop(state.folders), pending_folder: nil}

        String.match?(token, ~r/^<H3/i) ->
          %{state | pending_folder: text(captures)}

        String.match?(token, ~r/^<A/i) ->
          push_link(state, captures)

        String.match?(token, ~r/^<DD/i) ->
          note = captures |> Enum.at(3) |> clean_text()

          case state.acc do
            [entry | tail] -> %{state | acc: [Map.put(entry, "note", note) | tail]}
            _ -> state
          end

        true ->
          state
      end

    consume(rest, state)
  end

  defp push_link(state, captures) do
    attrs = Enum.at(captures, 1) || ""
    title = Enum.at(captures, 2) || ""
    href = attr(attrs, "HREF")

    if is_binary(href) and href != "" do
      folder = state.folders |> Enum.reverse() |> Enum.join(" / ")

      entry = %{
        "title" => text([title]) || href,
        "url" => href,
        "tags" => attr(attrs, "TAGS") || "",
        "folder" => folder,
        "category" => folder,
        "note" => nil
      }

      %{state | acc: [entry | state.acc]}
    else
      state
    end
  end

  defp link(bookmark) do
    tags =
      if blank(bookmark.tags) == "" do
        ""
      else
        ~s( TAGS="#{esc(bookmark.tags)}")
      end

    note =
      if blank(bookmark.note) == "" do
        ""
      else
        "\n<DD>#{esc(bookmark.note)}"
      end

    ~s(<DT><A HREF="#{esc(bookmark.url)}"#{tags}>#{esc(bookmark.title)}</A>#{note})
  end

  defp attr(attrs, name) do
    pattern = ~r/\b#{name}\s*=\s*("([^"]*)"|'([^']*)')/i

    case Regex.run(pattern, attrs || "") do
      [_, _, value, ""] -> decode(value)
      [_, _, "", value] -> decode(value)
      [_, _, value] -> decode(value)
      _ -> nil
    end
  end

  defp text([value | _]) when is_binary(value), do: clean_text(value)
  defp text(_), do: nil

  defp clean_text(nil), do: nil

  defp clean_text(value) do
    value
    |> String.replace(~r/<[^>]+>/, "")
    |> decode()
    |> String.trim()
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp pop([]), do: []
  defp pop([_ | rest]), do: rest

  defp blank(nil), do: ""
  defp blank(value), do: to_string(value) |> String.trim()

  defp decode(nil), do: nil

  defp decode(text) do
    text
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&#39;", "'")
    |> String.replace("&apos;", "'")
    |> String.replace("&amp;", "&")
  end

  defp esc(nil), do: ""

  defp esc(text) do
    text
    |> to_string()
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
