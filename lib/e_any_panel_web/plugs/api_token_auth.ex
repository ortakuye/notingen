defmodule EAnyPanelWeb.ApiTokenAuth do
  @moduledoc """
  Bearer authentication for `/api` and `/mcp`. The token is hashed and compared with
  the stored SHA-256 digest. Session cookies are not accepted here.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    case bearer_token(conn) do
      {:ok, token} ->
        case EAnyPanel.ApiTokens.verify(token) do
          {:ok, user, api_token} ->
            conn
            |> assign(:current_user, user)
            |> assign(:api_token, api_token)

          :error ->
            unauthorized(conn)
        end

      :error ->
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

          String.starts_with?(trimmed, "eany_") ->
            {:ok, trimmed}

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
