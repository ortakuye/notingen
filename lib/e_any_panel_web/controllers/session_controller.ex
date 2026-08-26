defmodule EAnyPanelWeb.SessionController do
  use EAnyPanelWeb, :controller

  @doc """
  Receives the signed login token produced by `SessionLive` after a successful
  password check, writes `user_id` into the Plug session, and redirects to the
  dashboard. Websockets cannot mutate the session, so this controller is the
  single place where the auth cookie is set.
  """
  def create(conn, %{"token" => token}) do
    case Phoenix.Token.verify(EAnyPanelWeb.Endpoint, "login", token, max_age: 60) do
      {:ok, user_id} ->
        conn
        |> put_session(:user_id, user_id)
        |> redirect(to: ~p"/admin")

      {:error, _} ->
        conn
        |> put_flash(:error, "Session expired, please log in again.")
        |> redirect(to: ~p"/login")
    end
  end

  @doc """
  Clears the session and redirects to login.
  """
  def delete(conn, _params) do
    conn
    |> clear_session()
    |> redirect(to: ~p"/login")
  end
end
