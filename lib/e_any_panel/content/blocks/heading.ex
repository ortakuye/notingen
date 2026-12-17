defmodule EAnyPanel.Content.Blocks.Heading do
  use EAnyPanel.Content.BlockType, type: "heading", label: "Başlık"

  def default_attrs, do: %{"text" => "", "level" => 1}

  def to_markdown(%{attrs: attrs}) do
    level = Map.get(attrs || %{}, "level", 1) |> clamp()
    text = Map.get(attrs || %{}, "text", "")
    String.duplicate("#", level) <> " " <> text
  end

  defp clamp(n) when is_integer(n) and n in 1..3, do: n
  defp clamp(_), do: 1
end
