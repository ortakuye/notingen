defmodule EAnyPanelWeb.NoteMdController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Notes.MdMirror

  def download(conn, %{"id" => id}) do
    user = conn.assigns.current_user

    if EAnyPanel.Accounts.personal_workspace?(user) do
      {filename, body} = MdMirror.download_body(user.id, id)
      send_download(conn, {:binary, body}, filename: filename)
    else
      conn
      |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
      |> redirect(to: ~p"/admin/dashboard")
    end
  end
end
