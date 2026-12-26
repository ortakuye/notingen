defmodule EAnyPanel.Capabilities.Modules.GuestApprovals do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "guest_approvals"
  def label, do: "Üyeliksiz Onay Notu ve İmza"
  def blurb, do: "Süreli link; yalnızca seçilen bloklar. Şifre ve kasa asla gitmez."
  def default_enabled?, do: false

  def nav_specs do
    [
      %{
        id: "guest_approvals",
        capability: id(),
        label: "Misafir onay",
        href: "/admin/notingen/moduller",
        icon: "hero-pencil-square",
        keywords: "misafir onay imza guest"
      }
    ]
  end
end
