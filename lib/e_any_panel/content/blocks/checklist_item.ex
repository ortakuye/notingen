defmodule EAnyPanel.Content.Blocks.ChecklistItem do
  use EAnyPanel.Content.BlockType,
    type: "checklist_item",
    label: "Alışveriş satırı",
    view_keys: [:shopping]

  def default_attrs, do: %{"text" => "", "quantity" => "1", "price" => nil}

  def to_markdown(%{attrs: attrs, checked: checked}) do
    mark = if checked, do: "x", else: " "
    text = Map.get(attrs || %{}, "text", "")
    qty = Map.get(attrs || %{}, "quantity", "1")
    "- [#{mark}] #{text} × #{qty}"
  end
end
