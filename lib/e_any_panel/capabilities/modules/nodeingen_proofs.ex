defmodule EAnyPanel.Capabilities.Modules.NodeingenProofs do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "nodeingen_proofs"
  def label, do: "NODEINGEN Kanıt ve Node Modu"
  def blurb, do: "Yerel Ed25519 kanıt. Zincir beklenmez; çapa arka planda, yalnızca hash."
  def default_enabled?, do: false

  def nav_specs do
    [
      %{
        id: "nodeingen_proofs",
        capability: id(),
        label: "NODEINGEN",
        href: "/admin/notingen/moduller",
        icon: "hero-finger-print",
        keywords: "nodeingen kanit node proof"
      }
    ]
  end
end
