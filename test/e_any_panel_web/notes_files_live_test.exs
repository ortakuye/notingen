defmodule EAnyPanelWeb.NotesFilesLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Notes}

  defp admin_conn(conn) do
    admin =
      Accounts.create_user!(%{
        email: "fileslv#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {Plug.Test.init_test_session(conn, %{user_id: admin.id}), admin}
  end

  test "dosyalar page creates note with single auto document_date", %{conn: conn} do
    {conn, admin} = admin_conn(conn)
    {:ok, view, html} = live(conn, "/admin/notingen/dosyalar")
    assert html =~ "Dosyalar"

    view
    |> form("#files-new", %{title: "Test not"})
    |> render_submit()

    html = render(view)
    assert html =~ "Test not"

    [note] = Notes.list_notes(admin.id)
    assert note.document_date == EAnyPanel.LocalTime.today()
    assert is_nil(note.due_at)
  end

  test "takvim page loads", %{conn: conn} do
    {conn, _admin} = admin_conn(conn)
    {:ok, _view, html} = live(conn, "/admin/notingen/takvim")
    assert html =~ "Calendar"
    assert html =~ "Belge tarihi"
  end
end
