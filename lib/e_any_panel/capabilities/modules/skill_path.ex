defmodule EAnyPanel.Capabilities.Modules.SkillPath do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "skill_path"
  def label, do: "Gelişim Yolu / Futbol · Fitness"
  def blurb, do: "İsteğe bağlı beceri yolu. Varsayılan kapalı. Futbol ve Fitness."
  def default_enabled?, do: false

  def nav_specs do
    EAnyPanel.SkillPath.Packs.playable()
    |> Enum.map(fn pack ->
      %{
        id: pack.id,
        capability: id(),
        label: pack.label,
        href: "/admin/notingen/gelisim?pack=#{pack.id}",
        icon: pack_icon(pack.id),
        keywords: "#{pack.label} #{pack.id} gelisim skill path"
      }
    end)
  end

  defp pack_icon("fitness"), do: "hero-heart"
  defp pack_icon("chess"), do: "hero-puzzle-piece"
  defp pack_icon(_), do: "hero-trophy"
end
