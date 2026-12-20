defmodule EAnyPanel.Nodeingen.Anchors.Base do
  @behaviour EAnyPanel.Nodeingen.Anchor

  def id, do: "base"

  def anchor(root_hash, opts) do
    EAnyPanel.Nodeingen.Anchors.Evm.anchor(root_hash, opts, "base")
  end
end
