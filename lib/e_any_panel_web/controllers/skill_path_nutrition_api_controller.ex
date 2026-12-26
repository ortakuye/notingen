defmodule EAnyPanelWeb.SkillPathNutritionApiController do
  @moduledoc """
  Token API for activity-agnostic nutrition tips and the daily check.
  Same JSON surface MCP and the portable CLI use. `activity` selects the catalog.
  """

  use EAnyPanelWeb, :controller

  alias EAnyPanel.SkillPath

  def show(conn, params) do
    user = current_user(conn)

    if SkillPath.enabled?(user.id) do
      json(conn, SkillPath.nutrition_snapshot(user.id, activity_param(params)))
    else
      disabled(conn)
    end
  end

  def check(conn, params) do
    user = current_user(conn)
    item_id = params["item"] || params["id"] || params["item_id"]

    case SkillPath.toggle_nutrition(user.id, item_id, activity_param(params)) do
      {:ok, payload} -> json(conn, payload.snapshot)
      {:error, :capability_disabled} -> disabled(conn)
      {:error, reason} -> unprocessable(conn, reason)
    end
  end

  def note(conn, params) do
    user = current_user(conn)

    case SkillPath.save_nutrition_note(user.id, params, activity_param(params)) do
      {:ok, payload} ->
        json(conn, %{
          snapshot: payload.snapshot,
          note: %{id: payload.note.id, title: payload.note.title, tags: payload.note.tags}
        })

      {:error, :capability_disabled} ->
        disabled(conn)

      {:error, reason} ->
        unprocessable(conn, reason)
    end
  end

  defp activity_param(params) do
    params["activity"] || params["activity_slug"] || params["track"]
  end

  defp current_user(conn), do: conn.assigns.current_user

  defp disabled(conn) do
    conn |> put_status(:forbidden) |> json(%{error: "capability_disabled"})
  end

  defp unprocessable(conn, reason) do
    conn |> put_status(:unprocessable_entity) |> json(%{error: to_string(reason)})
  end
end
