defmodule EAnyPanel.Documents.Markdown do
  @moduledoc """
  Small Markdown renderer for notes. Raw HTML in the source is escaped.
  Supported: headings, paragraphs, fenced code, lists, quotes, emphasis and http(s) links.
  """

  def to_html(source) when is_binary(source) do
    source
    |> String.replace("\r\n", "\n")
    |> String.replace("\r", "\n")
    |> String.split("\n")
    |> blocks([])
    |> Enum.reverse()
    |> Enum.map_join("\n", &render_block/1)
  end

  def to_html(_), do: ""

  defp blocks([], acc), do: acc
  defp blocks(["" | rest], acc), do: blocks(rest, acc)

  defp blocks(["```" <> _lang | rest], acc) do
    {code, rest} = Enum.split_while(rest, &(not String.starts_with?(&1, "```")))
    rest = if rest == [], do: [], else: tl(rest)
    blocks(rest, [{:code, code} | acc])
  end

  defp blocks([line | rest], acc) do
    cond do
      heading = heading(line) ->
        blocks(rest, [heading | acc])

      String.starts_with?(line, "- ") or String.starts_with?(line, "* ") ->
        {items, rest} = Enum.split_while(rest_with(line, rest), &list_item?/1)
        blocks(rest, [{:ul, Enum.map(items, &String.replace(&1, ~r/^[-*]\s+/, ""))} | acc])

      ordered?(line) ->
        {items, rest} = Enum.split_while(rest_with(line, rest), &ordered?/1)
        blocks(rest, [{:ol, Enum.map(items, &String.replace(&1, ~r/^\d+\.\s+/, ""))} | acc])

      String.starts_with?(line, "> ") ->
        {items, rest} = Enum.split_while(rest_with(line, rest), &String.starts_with?(&1, "> "))
        text = Enum.map_join(items, " ", &String.replace_prefix(&1, "> ", ""))
        blocks(rest, [{:quote, text} | acc])

      true ->
        {para, rest} = Enum.split_while(rest, &paragraph?/1)
        blocks(rest, [{:p, Enum.join([line | para], " ")} | acc])
    end
  end

  defp rest_with(line, rest), do: [line | rest]

  defp heading(line) do
    case Regex.run(~r/^(\#{1,6})\s+(.+)$/, line) do
      [_, marks, text] -> {:h, String.length(marks), text}
      _ -> nil
    end
  end

  defp list_item?(line), do: String.starts_with?(line, "- ") or String.starts_with?(line, "* ")
  defp ordered?(line), do: String.match?(line, ~r/^\d+\.\s+\S/)

  defp paragraph?(line),
    do:
      line != "" and heading(line) == nil and not list_item?(line) and not ordered?(line) and
        not String.starts_with?(line, "> ") and not String.starts_with?(line, "```")

  defp render_block({:h, level, text}), do: "<h#{level}>#{inline(text)}</h#{level}>"
  defp render_block({:p, text}), do: "<p>#{inline(text)}</p>"
  defp render_block({:quote, text}), do: "<blockquote><p>#{inline(text)}</p></blockquote>"

  defp render_block({:code, lines}) do
    "<pre><code>#{esc(Enum.join(lines, "\n"))}</code></pre>"
  end

  defp render_block({:ul, items}) do
    "<ul>" <> Enum.map_join(items, "", &"<li>#{inline(&1)}</li>") <> "</ul>"
  end

  defp render_block({:ol, items}) do
    "<ol>" <> Enum.map_join(items, "", &"<li>#{inline(&1)}</li>") <> "</ol>"
  end

  defp inline(text) do
    ~r/(`[^`]+`|\[[^\]]+\]\(https?:\/\/[^)\s]+\))/
    |> Regex.split(text, include_captures: true)
    |> Enum.map_join(&inline_piece/1)
  end

  defp inline_piece("`" <> rest) do
    code = String.trim_trailing(rest, "`")
    "<code>#{esc(code)}</code>"
  end

  defp inline_piece("[" <> rest) do
    case Regex.run(~r/^([^\]]+)\]\((https?:\/\/[^)\s]+)\)$/, rest) do
      [_, label, url] ->
        ~s(<a href="#{esc(url)}" rel="noopener noreferrer">#{format(label)}</a>)

      _ ->
        format("[" <> rest)
    end
  end

  defp inline_piece(text), do: format(text)

  defp format(text) do
    text
    |> esc()
    |> String.replace(~r/\*\*(.+?)\*\*/, "<strong>\\1</strong>")
    |> String.replace(~r/\*(.+?)\*/, "<em>\\1</em>")
    |> String.replace(
      ~r/==(.+?)==\{(sari|yesil|mavi|pembe)\}/,
      "<mark data-color=\"\\2\">\\1</mark>"
    )
    |> String.replace(~r/==(.+?)==/, "<mark data-color=\"sari\">\\1</mark>")
    |> String.replace(~r/\+\+~(.+?)~\+\+/, "<u data-style=\"hand\">\\1</u>")
    |> String.replace(~r/\+\+(.+?)\+\+/, "<u data-style=\"straight\">\\1</u>")
  end

  defp esc(text) do
    text
    |> to_string()
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
  end
end
