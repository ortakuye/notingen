defmodule EAnyPanel.GuestApprovals.Providers.ESign do
  @behaviour EAnyPanel.GuestApprovals.SignatureProvider

  def id, do: "esign"
  def tier, do: "official"
  def legal_claim, do: "external_esignature"
  def label, do: "E-imza yükleme (5070 / eIDAS hazır)"
end
