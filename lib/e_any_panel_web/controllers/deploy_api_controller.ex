defmodule EAnyPanelWeb.DeployApiController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.DeployGate

  def create(conn, params) do
    requester = conn.assigns[:deploy_requester] || "api"

    if self_approve_attempt?(params) do
      conn
      |> put_status(:forbidden)
      |> json(%{error: "human_approval_required"})
    else
      case DeployGate.create_request(params, requester) do
        {:ok, request} ->
          conn
          |> put_status(:created)
          |> json(%{request: DeployGate.public_map(request)})

        {:error, changeset} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: "invalid", details: changeset_errors(changeset)})
      end
    end
  end

  def approve(conn, _params) do
    conn
    |> put_status(:forbidden)
    |> json(%{error: "human_approval_required"})
  end

  def reject(conn, _params) do
    conn
    |> put_status(:forbidden)
    |> json(%{error: "human_approval_required"})
  end

  def claim(conn, params) do
    case DeployGate.claim(params) do
      {:ok, payload} ->
        json(conn, %{
          request_id: payload.request.id,
          ticket: payload.ticket,
          commit_sha: payload.commit_sha,
          branch: payload.branch,
          target_app: payload.target_app,
          expires_at: DeployGate.public_map(payload.request).expires_at
        })

      {:error, :none_available} ->
        conn |> put_status(:not_found) |> json(%{error: "none_available"})

      {:error, :sha_mismatch} ->
        conn |> put_status(:conflict) |> json(%{error: "sha_mismatch"})

      {:error, :expired} ->
        conn |> put_status(:gone) |> json(%{error: "expired"})

      {:error, :already_consumed} ->
        conn |> put_status(:conflict) |> json(%{error: "already_consumed"})

      {:error, :gate_secret_missing} ->
        conn |> put_status(:service_unavailable) |> json(%{error: "gate_secret_missing"})

      {:error, reason} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: to_string(reason)})
    end
  end

  def report(conn, %{"id" => id} = params) do
    case DeployGate.report(id, params) do
      {:ok, request} ->
        json(conn, %{request: DeployGate.public_map(request)})

      {:error, :not_found} ->
        conn |> put_status(:not_found) |> json(%{error: "not_found"})

      {:error, :not_claimed} ->
        conn |> put_status(:conflict) |> json(%{error: "not_claimed"})

      {:error, :invalid_status} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: "invalid_status"})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "invalid", details: changeset_errors(changeset)})
    end
  end

  defp self_approve_attempt?(params) when is_map(params) do
    status = params["status"] || params[:status]
    approved = params["approved"] || params[:approved]

    status in ["approved", "rejected", "running", "succeeded"] or approved in [true, "true", "1"]
  end

  defp changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  rescue
    ArgumentError -> %{invalid: ["invalid"]}
  end
end
