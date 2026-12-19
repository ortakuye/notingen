defmodule EAnyPanel.Notes.Storage.Desktop do
  @moduledoc """
  Desktop local files are written by the browser via File System Access API.
  Server only stores path hints and schedules client sync jobs.
  """
  @behaviour EAnyPanel.Notes.Storage

  def id, do: "desktop"
  def label, do: "Bilgisayarım"
  def available?, do: true

  def read(_user_id, _note, _meta), do: {:error, :client_side}
  def write(_user_id, note, _body, _meta), do: {:ok, note}
  def delete(_user_id, _note, _meta), do: :ok
end
