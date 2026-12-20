defmodule EAnyPanel.GuestApprovals.Providers.Wet do
  @behaviour EAnyPanel.GuestApprovals.SignatureProvider

  def id, do: "wet"
  def tier, do: "fast_free"
  def legal_claim, do: "wet_capture"
  def label, do: "Islak imza (çizim)"
end
