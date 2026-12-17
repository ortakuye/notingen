defmodule EAnyPanelWeb.BrokerController do
  @moduledoc """
  NOTINGEN brokered secret use. Agent presents a short-lived grant token;
  the server injects the secret into an outbound request and never returns it.
  """

  use EAnyPanelWeb, :controller

  alias EAnyPanel.VaultRequests

  def http(conn, params) do
    user = conn.assigns.current_user
    grant = params["grant_token"] || params["grant"]
    url = params["url"]

    opts = %{
      url: url,
      method: method(params["method"]),
      header: params["header"],
      scheme: params["scheme"]
    }

    case VaultRequests.broker_http(user.id, grant, opts) do
      {:ok, result} ->
        json(conn, %{ok: true, upstream: result})

      {:error, :invalid_grant} ->
        conn |> put_status(:unauthorized) |> json(%{error: "invalid_grant"})

      {:error, :grant_expired} ->
        conn |> put_status(:gone) |> json(%{error: "grant_expired"})

      {:error, :grant_used} ->
        conn |> put_status(:gone) |> json(%{error: "grant_used"})

      {:error, :broker_upstream_failed} ->
        conn |> put_status(:bad_gateway) |> json(%{error: "upstream_failed"})

      {:error, reason} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: to_string(reason)})
    end
  end

  defp method(nil), do: :get
  defp method(m) when is_atom(m), do: m

  defp method(m) when is_binary(m) do
    String.downcase(m) |> String.to_existing_atom()
  rescue
    _ -> :get
  end
end
