defmodule EAnyPanel.GuestApprovals.SignatureProvider do
  @moduledoc """
  Pluggable signature providers from instant/free to official e-signature.
  Drawn or PIN approvals never claim to be a qualified 5070 / eIDAS signature.
  """

  @callback id() :: String.t()
  @callback tier() :: String.t()
  @callback legal_claim() :: String.t()
  @callback label() :: String.t()
end
