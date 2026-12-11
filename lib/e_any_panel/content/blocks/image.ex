defmodule EAnyPanel.Content.Blocks.Image do
  use EAnyPanel.Content.BlockType, type: "image", label: "Görsel"

  def default_attrs, do: %{"url" => "", "alt" => ""}

  def to_markdown(%{attrs: attrs}) do
    alt = Map.get(attrs || %{}, "alt", "")
    url = Map.get(attrs || %{}, "url", "")
    "![#{alt}](#{url})"
  end
end
