defmodule EAnyPanelWeb.PageController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Accounts

  def home(conn, _params) do
    case get_session(conn, :user_id) do
      nil ->
        render_landing(conn)

      user_id ->
        if Accounts.get_user(user_id) do
          redirect(conn, to: EAnyPanel.Node.home_path())
        else
          conn
          |> clear_session()
          |> render_landing()
        end
    end
  end

  defp render_landing(conn) do
    description =
      gettext(
        "NOTINGEN matters. Personal and professional operations hub: notes, passwords, messages, files, calendar, and MCP/AI connectors — under your control."
      )

    conn
    |> put_layout(false)
    |> assign(:page_title, "NOTINGEN matters")
    |> assign(:page_description, description)
    |> render(:home)
  end
end
