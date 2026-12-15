defmodule EAnyPanel.Notes.Storage.Mobile do
  @moduledoc "Mobile local files via Capacitor / share-target (client-side)."
  @behaviour EAnyPanel.Notes.Storage

  def id, do: "mobile"
  def label, do: "Telefonum"
  def available?, do: true

  def read(_user_id, _note, _meta), do: {:error, :client_side}
  def write(_user_id, note, _body, _meta), do: {:ok, note}
  def delete(_user_id, _note, _meta), do: :ok
end
