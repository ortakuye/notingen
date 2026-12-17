defmodule EAnyPanel.Content.Blocks.File do
  use EAnyPanel.Content.BlockType, type: "file", label: "Dosya"

  def default_attrs, do: %{"title" => "", "path" => "", "document_id" => nil}

  def to_markdown(%{attrs: attrs}) do
    title = Map.get(attrs || %{}, "title", "Dosya")
    path = Map.get(attrs || %{}, "path", "")
    "📎 #{title} (`#{path}`)"
  end
end
