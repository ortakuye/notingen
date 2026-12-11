defmodule EAnyPanelWeb.PublicNoteControllerTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, Hub, Sharing}

  test "public slug serves note; unshare returns 404", %{conn: conn} do
    owner =
      Accounts.create_user!(%{
        email: "pub#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, note} =
      Hub.save(owner.id, nil, %{
        "kind" => "note",
        "title" => "Açık not",
        "body" => "herkese",
        "status" => "open"
      })

    {:ok, shared} = Sharing.share_note!(owner, note.id, "public", true)
    conn = get(conn, ~p"/p/#{shared.public_slug}")
    assert html_response(conn, 200) =~ "Açık not"

    {:ok, _} = Sharing.unshare_note!(owner, note.id)
    conn = get(build_conn(), ~p"/p/#{shared.public_slug}")
    assert text_response(conn, 404) =~ "Not Found"
  end
end
