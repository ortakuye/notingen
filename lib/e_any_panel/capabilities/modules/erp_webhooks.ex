defmodule EAnyPanel.Capabilities.Modules.ErpWebhooks do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "erp_webhooks"
  def label, do: "SAP / ERP / CRM / Banka Onay Kapısı"
  def blurb, do: "SAP F110 ve diğer sistemler POST /api/approvals ile N-of-M karta düşer."
  def default_enabled?, do: false
end
