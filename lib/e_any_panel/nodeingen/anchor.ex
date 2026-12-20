defmodule EAnyPanel.Nodeingen.Anchor do
  @moduledoc """
  Pluggable async Merkle batch anchor. Adapters receive hashes only.
  """

  @callback id() :: String.t()
  @callback anchor(root_hash :: String.t(), opts :: map()) ::
              {:ok, map()} | {:error, term()}

  def adapter("none"), do: EAnyPanel.Nodeingen.Anchors.None
  def adapter("opentimestamps"), do: EAnyPanel.Nodeingen.Anchors.OpenTimestamps
  def adapter("base"), do: EAnyPanel.Nodeingen.Anchors.Base
  def adapter("avalanche_c_chain"), do: EAnyPanel.Nodeingen.Anchors.AvalancheCChain
  def adapter(_), do: EAnyPanel.Nodeingen.Anchors.None

  def adapters, do: ~w(none opentimestamps base avalanche_c_chain)
end
