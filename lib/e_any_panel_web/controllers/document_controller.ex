defmodule EAnyPanelWeb.DocumentController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Documents

  def download(conn, %{"id" => id}) do
    case Documents.get(conn.assigns.current_user.id, id) do
      nil ->
        conn
        |> put_flash(:error, "Dosya bulunamadı.")
        |> redirect(to: ~p"/admin/documents")

      doc ->
        filename = Path.basename(doc.relative_path)
        send_download(conn, {:binary, doc.body || ""}, filename: filename)
    end
  end
end
