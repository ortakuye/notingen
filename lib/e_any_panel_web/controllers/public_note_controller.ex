defmodule EAnyPanelWeb.PublicNoteController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Sharing

  def show(conn, %{"slug" => slug}) do
    case Sharing.get_public_note(slug) do
      {:ok, note} ->
        conn
        |> assign(:page_title, note.title)
        |> put_root_layout(html: {EAnyPanelWeb.Layouts, :root})
        |> render(:show, note: note)

      {:error, _} ->
        conn
        |> put_status(:not_found)
        |> text("Not Found")
    end
  end
end
