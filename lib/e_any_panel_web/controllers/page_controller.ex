defmodule EAnyPanelWeb.PageController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Accounts

  @page_description "NOTINGEN matters. Kişisel ve profesyonel operasyon merkezi: notlar, şifreler, mesajlar, dosyalar, takvim ve MCP/AI bağlantıları — senin kontrolünde."

  def home(conn, _params) do
    case get_session(conn, :user_id) do
      nil ->
        render_landing(conn)

      user_id ->
        if Accounts.get_user(user_id) do
          redirect(conn, to: ~p"/admin/notingen")
        else
          conn
          |> clear_session()
          |> render_landing()
        end
    end
  end

  defp render_landing(conn) do
    conn
    |> put_layout(false)
    |> assign(:page_title, "NOTINGEN matters")
    |> assign(:page_description, @page_description)
    |> render(:home)
  end
end
