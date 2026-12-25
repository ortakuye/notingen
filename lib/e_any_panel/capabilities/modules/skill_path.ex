defmodule EAnyPanel.Capabilities.Modules.SkillPath do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "skill_path"
  def label, do: "Gelişim Yolu / Futbol"
  def blurb, do: "İsteğe bağlı beceri yolu. Varsayılan kapalı. İlk paket Futbol."
  def default_enabled?, do: false
end
