defmodule EAnyPanel.Capabilities.Modules.Blog do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "blog"
  def label, do: "Blog"
  def blurb, do: "Yayınladığın notlar herkese açık blog olur. Varsayılan kapalı."
  def default_enabled?, do: false

  def nav_specs do
    [
      %{
        id: "blog",
        capability: id(),
        label: "Blog",
        href: "/admin/notingen/blog",
        icon: "hero-globe-alt",
        keywords: "blog yayin publish"
      }
    ]
  end
end
