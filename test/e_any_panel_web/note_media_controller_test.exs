defmodule EAnyPanelWeb.NoteMediaControllerTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, Hub}

  defp user! do
    Accounts.create_user!(%{
      email: "medya#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "viewer"
    })
  end

  test "owner can upload and read note media, another user cannot", %{conn: conn} do
    owner = user!()
    other = user!()

    {:ok, note} =
      Hub.save(owner.id, nil, %{
        "kind" => "note",
        "title" => "Yazi",
        "body" => "metin",
        "status" => "open"
      })

    path = "/tmp/blog-media/portrait.jpg"

    upload = %Plug.Upload{path: path, filename: "kare.jpg", content_type: "image/jpeg"}

    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: owner.id})
      |> post("/admin/notingen/n/#{note.id}/medya", %{"file" => upload})

    body = json_response(conn, 200)
    assert body["markdown"] =~ "notingen-media:"

    conn =
      build_conn()
      |> Plug.Test.init_test_session(%{user_id: owner.id})
      |> get("/admin/notingen/medya/#{body["token"]}")

    assert response(conn, 200)

    conn =
      build_conn()
      |> Plug.Test.init_test_session(%{user_id: other.id})
      |> get("/admin/notingen/medya/#{body["token"]}")

    assert response(conn, 404)
  end
end
