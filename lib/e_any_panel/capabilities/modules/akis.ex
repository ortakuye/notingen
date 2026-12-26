defmodule EAnyPanel.Capabilities.Modules.Akis do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "akis"
  def label, do: "Akış"
  def blurb, do: "Kişisel RSS, evrensel pin ve isteğe bağlı Ortak Akış. Varsayılan kapalı."
  def default_enabled?, do: false

  def nav_specs do
    [
      %{
        id: "akis",
        capability: id(),
        label: "Akış",
        href: "/admin/notingen/akis",
        icon: "hero-rss",
        keywords: "akis feed rss pin"
      }
    ]
  end
end
