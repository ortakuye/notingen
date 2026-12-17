defmodule EAnyPanel.Content.Blocks.Divider do
  use EAnyPanel.Content.BlockType, type: "divider", label: "Ayırıcı"

  def to_markdown(_), do: "---"
end
