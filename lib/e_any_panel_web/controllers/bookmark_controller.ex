defmodule EAnyPanelWeb.BookmarkController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Panel

  def export(conn, _params) do
    html = Panel.export_bookmarks_html()
    send_download(conn, {:binary, html}, filename: "yer-imleri.html")
  end
end
