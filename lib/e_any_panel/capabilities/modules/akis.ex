defmodule EAnyPanel.Capabilities.Modules.Akis do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "akis"
  def label, do: "Akış"
  def blurb, do: "Kişisel RSS, evrensel pin ve isteğe bağlı Ortak Akış. Varsayılan kapalı."
  def default_enabled?, do: false
end
