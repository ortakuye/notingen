defmodule EAnyPanel.Audit do
  @moduledoc "Who / what / when / which tool — for Control Center and MCP."

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Audit.Event

  def log(user_id, action, resource_type, resource_id, meta \\ %{}, details \\ %{}) do
    meta = stringify(meta)
    details = stringify(details)

    %Event{}
    |> Event.changeset(%{
      user_id: user_id,
      action: to_string(action),
      resource_type: to_string(resource_type || ""),
      resource_id: resource_id && to_string(resource_id),
      actor_kind: meta["actor_kind"] || "user",
      tool: meta["tool"] || meta["actor"] || "",
      ip: meta["ip"] || "",
      details: details
    })
    |> Repo.insert()
  rescue
    _ -> {:error, :audit_failed}
  end

  def recent(user_id, limit \\ 50) do
    Repo.all(
      from e in Event,
        where: e.user_id == ^user_id,
        order_by: [desc: e.inserted_at],
        limit: ^limit
    )
  end

  @doc "Control Center: vault / broker / approval trail only (never includes secrets)."
  def vault_recent(user_id, limit \\ 40) do
    Repo.all(
      from e in Event,
        where:
          e.user_id == ^user_id and
            (like(e.action, "vault_%") or e.resource_type == "vault_request"),
        order_by: [desc: e.inserted_at],
        limit: ^limit
    )
  end

  defp stringify(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
  end

  defp stringify(_), do: %{}
end
