defmodule EAnyPanel.Capabilities.Modules.GuestApprovals do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "guest_approvals"
  def label, do: "Üyeliksiz Onay Notu ve İmza"
  def blurb, do: "Süreli link; yalnızca seçilen bloklar. Şifre ve kasa asla gitmez."
  def default_enabled?, do: false
end
