defmodule EAnyPanel.Nodeingen.Anchors.AvalancheCChain do
  @behaviour EAnyPanel.Nodeingen.Anchor

  def id, do: "avalanche_c_chain"

  def anchor(root_hash, opts) do
    EAnyPanel.Nodeingen.Anchors.Evm.anchor(root_hash, opts, "avalanche_c_chain")
  end
end
