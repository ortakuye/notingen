defmodule EAnyPanel.Content.Blocks.Todo do
  use EAnyPanel.Content.BlockType,
    type: "todo",
    label: "Yapılacak",
    view_keys: [:todos, :due_today, :reminders]

  def default_attrs, do: %{"text" => "", "recurrence" => "none"}

  def to_markdown(%{attrs: attrs, checked: checked, due_at: due}) do
    mark = if checked, do: "x", else: " "
    text = Map.get(attrs || %{}, "text", "")
    due_part = if due, do: " (#{DateTime.to_iso8601(due)})", else: ""
    "- [#{mark}] #{text}#{due_part}"
  end
end
