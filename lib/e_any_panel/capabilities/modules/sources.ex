defmodule EAnyPanel.Capabilities.Modules.Sources do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "sources"
  def label, do: "Kaynaklar"

  def blurb,
    do: "YouTube, blog ve paylaşılan bağlantılar gizli not olarak gelir. Varsayılan kapalı."

  def default_enabled?, do: false

  def nav_specs do
    [
      %{
        id: "sources",
        capability: id(),
        label: "Kaynaklar",
        href: "/admin/notingen/kaynaklar",
        icon: "hero-arrow-down-tray",
        keywords: "kaynak youtube rss instagram linkedin"
      }
    ]
  end
end
