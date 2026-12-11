defmodule EAnyPanel.Documents.Tsv do
  @moduledoc """
  Parses and renders tab-separated tables. The stored body stays the exact TSV text.
  """

  def rows(body) when is_binary(body) do
    body
    |> String.replace("\r\n", "\n")
    |> String.replace("\r", "\n")
    |> String.split("\n")
    |> Enum.map(&String.split(&1, "\t"))
    |> Enum.reject(&(&1 == [""]))
  end

  def rows(_), do: []

  def to_html(body) do
    case rows(body) do
      [] ->
        "<p>Boş tablo</p>"

      [headers | data] ->
        head = Enum.map_join(headers, "", &"<th>#{esc(&1)}</th>")

        body_rows =
          Enum.map_join(data, "", fn row ->
            cells = Enum.map_join(pad(row, length(headers)), "", &"<td>#{esc(&1)}</td>")
            "<tr>#{cells}</tr>"
          end)

        ~s(<div class="overflow-x-auto"><table class="table table-zebra table-sm"><thead><tr>#{head}</tr></thead><tbody>#{body_rows}</tbody></table></div>)
    end
  end

  defp pad(row, width) when length(row) >= width, do: Enum.take(row, width)
  defp pad(row, width), do: row ++ List.duplicate("", width - length(row))

  defp esc(text) do
    text
    |> to_string()
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
  end
end
