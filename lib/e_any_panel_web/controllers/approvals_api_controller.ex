defmodule EAnyPanelWeb.ApprovalsApiController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.ErpWebhooks

  def create(conn, params) do
    user = conn.assigns.current_user

    case ErpWebhooks.create(user.id, params) do
      {:ok, body, :created} ->
        conn |> put_status(:created) |> json(%{approval: body})

      {:ok, body, :duplicate} ->
        conn |> put_status(:ok) |> json(%{approval: body, duplicate: true})

      {:error, :capability_disabled} ->
        conn |> put_status(:forbidden) |> json(%{error: "capability_disabled"})

      {:error, reason} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: to_string(reason)})
    end
  end

  def show(conn, %{"id" => id}) do
    user = conn.assigns.current_user

    case ErpWebhooks.get(user.id, id) do
      {:ok, body} -> json(conn, %{approval: body})
      {:error, :not_found} -> conn |> put_status(:not_found) |> json(%{error: "not_found"})
    end
  end
end
