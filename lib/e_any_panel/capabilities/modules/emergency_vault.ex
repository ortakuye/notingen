defmodule EAnyPanel.Capabilities.Modules.EmergencyVault do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "emergency_vault"
  def label, do: "Acil Durum / Dijital Miras Kasası"
  def blurb, do: "N-of-M vasi ve isteğe bağlı hareketsizlik. Sırlar düz metin çıkmaz."
  def default_enabled?, do: false
end
