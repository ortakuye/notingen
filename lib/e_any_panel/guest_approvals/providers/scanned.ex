defmodule EAnyPanel.GuestApprovals.Providers.Scanned do
  @behaviour EAnyPanel.GuestApprovals.SignatureProvider

  def id, do: "scanned"
  def tier, do: "fast_free"
  def legal_claim, do: "scanned_wet_document"
  def label, do: "Taranmış ıslak imza"
end
