defmodule EAnyPanel.Notes.Storage.Server do
  @moduledoc "Persists note body on NOTINGEN (encrypted DB)."
  @behaviour EAnyPanel.Notes.Storage

  def id, do: "server"
  def label, do: "NOTINGEN Sunucum"
  def available?, do: true

  def read(_user_id, note, _meta) do
    case Map.get(note, :body) || Map.get(note, "body") do
      nil -> {:error, :not_on_server}
      body -> {:ok, body}
    end
  end

  def write(_user_id, note, body, _meta) do
    {:ok, Map.put(note, :body, body)}
  end

  def delete(_user_id, _note, _meta), do: :ok
end
