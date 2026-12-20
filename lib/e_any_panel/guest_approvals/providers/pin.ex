defmodule EAnyPanel.GuestApprovals.Providers.Pin do
  @behaviour EAnyPanel.GuestApprovals.SignatureProvider

  def id, do: "pin"
  def tier, do: "fast_free"
  def legal_claim, do: "local_ed25519"
  def label, do: "Tek dokunuş / PIN"
end
