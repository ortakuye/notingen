defmodule EAnyPanelWeb.ApiTokenAuth do
  @moduledoc """
  Bearer authentication for `/api`. The token is hashed and compared with
  the stored SHA-256 digest. Session cookies are not accepted here.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    with ["Bearer " <> token] <- get_req_header(conn, "authorization"),
         {:ok, user, api_token} <- EAnyPanel.ApiTokens.verify(token) do
      conn
      |> assign(:current_user, user)
      |> assign(:api_token, api_token)
    else
      _ ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(401, Jason.encode!(%{error: "unauthorized"}))
        |> halt()
    end
  end
end
