defmodule EAnyPanel.Capabilities.Modules.SkillPath do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "skill_path"
  def label, do: "Gelişim Yolu / Futbol · Fitness"
  def blurb, do: "İsteğe bağlı beceri yolu. Varsayılan kapalı. Futbol ve Fitness."
  def default_enabled?, do: false
end
