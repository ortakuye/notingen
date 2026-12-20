defmodule EAnyPanel.Capabilities.Modules.LiveTriggers do
  @behaviour EAnyPanel.Capabilities.Capability

  def id, do: "live_triggers"
  def label, do: "Canlı Not Kuralları"
  def blurb, do: "Tarih, fiyat veya tekrarlayan kontrol. Editör sade kalır."
  def default_enabled?, do: false
end
