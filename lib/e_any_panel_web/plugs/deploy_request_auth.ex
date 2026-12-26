defmodule EAnyPanelWeb.Plugs.DeployRequestAuth do
  @moduledoc """
  Auth for creating pending deploy requests.

  Accepts either `NOTINGEN_DEPLOY_API_TOKEN` or an existing admin API token
  (`Authorization: Bearer eany_…`). Session cookies are not accepted.
  This plug never grants approve/reject.
  """

  import Plug.Conn

  alias EAnyPanel.Accounts
  alias EAnyPanel.ApiTokens
  alias EAnyPanel.DeployGate

  def init(opts), do: opts

  def call(conn, _opts) do
    case bearer_token(conn) do
      {:ok, token} ->
        cond do
          dedicated_token_match?(token) ->
            assign(conn, :deploy_requester, "deploy-api")

          true ->
            case ApiTokens.verify(token) do
              {:ok, user, api_token} ->
                if Accounts.admin?(user) do
                  conn
                  |> assign(:current_user, user)
                  |> assign(:api_token, api_token)
                  |> assign(:deploy_requester, requester_label(user, api_token))
                else
                  unauthorized(conn)
                end

              :error ->
                unauthorized(conn)
            end
        end

      :error ->
        unauthorized(conn)
    end
  end

  defp dedicated_token_match?(token) do
    case DeployGate.api_token() do
      expected when is_binary(expected) -> DeployGate.secure_token_match?(token, expected)
      _ -> false
    end
  end

  defp requester_label(user, api_token) do
    prefix = api_token.token_prefix || "eany"
    "#{user.email} · #{prefix}"
  end

  defp bearer_token(conn) do
    case get_req_header(conn, "authorization") do
      [header] when is_binary(header) ->
        trimmed = String.trim(header)

        cond do
          match?("Bearer " <> _, trimmed) or match?("bearer " <> _, trimmed) ->
            token =
              trimmed
              |> String.split(" ", parts: 2)
              |> Enum.at(1, "")
              |> String.trim()

            if token != "", do: {:ok, token}, else: :error

          true ->
            :error
        end

      _ ->
        :error
    end
  end

  defp unauthorized(conn) do
    conn
    |> put_resp_header("www-authenticate", "Bearer")
    |> put_resp_content_type("application/json")
    |> send_resp(401, Jason.encode!(%{error: "unauthorized"}))
    |> halt()
  end
end
