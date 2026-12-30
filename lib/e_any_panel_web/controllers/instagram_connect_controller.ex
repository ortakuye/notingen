defmodule EAnyPanelWeb.InstagramConnectController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Sources
  alias EAnyPanel.Sources.Instagram

  def start(conn, _params) do
    if Instagram.configured?() do
      state = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)

      conn
      |> put_session(:instagram_oauth_state, state)
      |> redirect(external: Instagram.authorize_url(redirect_uri(conn), state))
    else
      conn
      |> put_flash(:error, "Instagram bağlı değil.")
      |> redirect(to: ~p"/admin/notingen/kaynaklar")
    end
  end

  def callback(conn, %{"code" => code, "state" => state}) do
    if state == get_session(conn, :instagram_oauth_state) do
      case Sources.connect_instagram(conn.assigns.current_user, code, redirect_uri(conn)) do
        {:ok, _} ->
          conn
          |> delete_session(:instagram_oauth_state)
          |> put_flash(:info, "Instagram bağlandı. Gönderiler gizli gelir.")
          |> redirect(to: ~p"/admin/notingen/kaynaklar")

        {:error, _} ->
          conn
          |> put_flash(:error, "Instagram bağlanamadı.")
          |> redirect(to: ~p"/admin/notingen/kaynaklar")
      end
    else
      conn
      |> put_flash(:error, "Instagram dönüşü doğrulanamadı.")
      |> redirect(to: ~p"/admin/notingen/kaynaklar")
    end
  end

  def callback(conn, _params) do
    conn
    |> put_flash(:error, "Instagram izni verilmedi.")
    |> redirect(to: ~p"/admin/notingen/kaynaklar")
  end

  defp redirect_uri(conn) do
    "#{conn.scheme}://#{conn.host}/admin/notingen/kaynaklar/instagram/donus"
  end
end
