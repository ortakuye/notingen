defmodule EAnyPanelWeb.Plugs.DeployerAuth do
  @moduledoc """
  Auth for the pull-only server deployer (`NOTINGEN_DEPLOYER_TOKEN`).
  """

  import Plug.Conn

  alias EAnyPanel.DeployGate

  def init(opts), do: opts

  def call(conn, _opts) do
    expected = DeployGate.deployer_token()

    case {expected, bearer_token(conn)} do
      {token, {:ok, given}} when is_binary(token) ->
        if DeployGate.secure_token_match?(given, token) do
          assign(conn, :deployer?, true)
        else
          unauthorized(conn)
        end

      {nil, _} ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(503, Jason.encode!(%{error: "deployer_token_missing"}))
        |> halt()

      _ ->
        unauthorized(conn)
    end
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
