defmodule EAnyPanelWeb.BlogExportController do
  use EAnyPanelWeb, :controller

  def show(conn, _params) do
    payload = EAnyPanel.Blog.export(conn.assigns.current_user)

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header("content-disposition", "attachment; filename=\"blog.json\"")
    |> send_resp(200, Jason.encode!(payload))
  end
end
