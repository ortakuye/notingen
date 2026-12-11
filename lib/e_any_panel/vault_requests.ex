defmodule EAnyPanel.VaultRequests do
  @moduledoc """
  Approval-only vault operations. Never stores or returns password values.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.VaultRequests.Request

  @actions ~w(store reveal copy rotate delete)

  def create(user_id, attrs, meta \\ %{}) do
    attrs = stringify(attrs)
    action = attrs["action"] || "store"
    title = String.trim(attrs["title"] || attrs["label"] || "Vault item")

    if action in @actions do
      %Request{user_id: user_id}
      |> Request.changeset(%{
        "action" => action,
        "title" => title,
        "status" => "pending",
        "reason" => attrs["reason"] || "",
        "requested_by" => meta["tool"] || meta["actor"] || "mcp"
      })
      |> Repo.insert()
    else
      {:error, :invalid_action}
    end
  end

  def list_pending(user_id) do
    Repo.all(
      from r in Request,
        where: r.user_id == ^user_id and r.status == "pending",
        order_by: [desc: r.inserted_at]
    )
    |> Enum.map(&public/1)
  end

  def decide(user_id, id, status) when status in ["approved", "denied"] do
    case Repo.get_by(Request, id: id, user_id: user_id) do
      nil ->
        {:error, :not_found}

      req ->
        req
        |> Request.changeset(%{"status" => status})
        |> Repo.update()
        |> case do
          {:ok, r} -> {:ok, public(r)}
          error -> error
        end
    end
  end

  defp public(r) do
    %{
      id: r.id,
      action: r.action,
      title: r.title,
      status: r.status,
      reason: r.reason,
      requested_by: r.requested_by,
      inserted_at: r.inserted_at
    }
  end

  defp stringify(map) when is_map(map), do: Map.new(map, fn {k, v} -> {to_string(k), v} end)
end
