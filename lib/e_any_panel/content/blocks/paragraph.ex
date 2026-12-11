defmodule EAnyPanel.Content.Blocks.Paragraph do
  use EAnyPanel.Content.BlockType, type: "paragraph", label: "Metin"

  def default_attrs, do: %{"text" => ""}

  def to_markdown(%{attrs: attrs}), do: Map.get(attrs || %{}, "text", "")
end
