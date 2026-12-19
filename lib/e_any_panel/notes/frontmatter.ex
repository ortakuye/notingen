defmodule EAnyPanel.Notes.Frontmatter do
  @moduledoc """
  YAML frontmatter for NOTINGEN-managed Markdown.

  Never inject into external files without user permission.
  """

  @doc "Parse leading YAML frontmatter; returns {meta_map, body}."
  def split(markdown) when is_binary(markdown) do
    case Regex.run(~r/\A---\r?\n(.*?)\r?\n---\r?\n(.*)\z/s, markdown) do
      [_, yaml, body] -> {parse_simple_yaml(yaml), body}
      _ -> {%{}, markdown}
    end
  end

  def split(_), do: {%{}, ""}

  @doc "Render meta + body. Only call for NOTINGEN-managed files."
  def render(meta, body) when is_map(meta) and is_binary(body) do
    lines =
      meta
      |> Enum.sort_by(fn {k, _} -> to_string(k) end)
      |> Enum.map(fn {k, v} -> "#{k}: #{yaml_value(v)}" end)
      |> Enum.join("\n")

    "---\n#{lines}\n---\n\n#{body}"
  end

  def from_note(note, body) do
    meta = %{
      "id" => note.note_uid,
      "title" => note.title,
      "created_at" => note.inserted_at && DateTime.to_iso8601(note.inserted_at),
      "document_date" => note.document_date && Date.to_iso8601(note.document_date),
      "due_at" => note.due_at && DateTime.to_iso8601(note.due_at),
      "completed_at" => note.completed_at && DateTime.to_iso8601(note.completed_at),
      "updated_at" => note.updated_at && DateTime.to_iso8601(note.updated_at),
      "status" => note.workflow_status,
      "priority" => note.priority,
      "customer" => note.customer,
      "project" => note.project,
      "module" => note.sap_module,
      "timezone" => note.timezone || "Europe/Istanbul",
      "all_day" => note.all_day
    }

    render(meta, body || "")
  end

  # Minimal YAML subset (key: value) — enough for our fields; no nested invent.
  defp parse_simple_yaml(yaml) do
    yaml
    |> String.split("\n")
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [k, v] -> Map.put(acc, String.trim(k), String.trim(v))
        _ -> acc
      end
    end)
  end

  defp yaml_value(nil), do: "null"
  defp yaml_value(true), do: "true"
  defp yaml_value(false), do: "false"
  defp yaml_value(v) when is_binary(v), do: v
  defp yaml_value(v), do: to_string(v)
end
