defmodule EAnyPanel.Notes.Storage.Stub do
  @moduledoc "Placeholder for Google Drive / OneDrive (Later)."
  @behaviour EAnyPanel.Notes.Storage

  def id, do: "stub"
  def label, do: "Sonraki sürüm"
  def available?, do: false

  def read(_user_id, _note, _meta), do: {:error, :not_enabled}
  def write(_user_id, _note, _body, _meta), do: {:error, :not_enabled}
  def delete(_user_id, _note, _meta), do: {:error, :not_enabled}
end
