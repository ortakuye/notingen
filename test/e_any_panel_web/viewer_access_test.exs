defmodule EAnyPanelWeb.ViewerAccessTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  alias EAnyPanel.{Accounts, Hub}

  defp user(role) do
    Accounts.create_user!(%{
      email: "#{role}#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: role
    })
  end

  test "viewer can open their own notes", %{conn: conn} do
    viewer = user("viewer")
    conn = Plug.Test.init_test_session(conn, %{user_id: viewer.id})
    assert {:ok, view, _html} = live(conn, "/admin/notingen")
    assert has_element?(view, "#notes-home")
  end

  test "viewer cannot open admin pages", %{conn: conn} do
    viewer = user("viewer")

    for path <- [
          "/admin/dashboard",
          "/admin/notingen/sunucular",
          "/admin/notingen/deploy",
          "/admin/notingen/sunucu-ayrimi"
        ] do
      conn = Plug.Test.init_test_session(conn, %{user_id: viewer.id})
      assert {:error, {:redirect, %{to: "/admin/notingen"}}} = live(conn, path)
    end
  end

  test "one user cannot read or edit another user's note" do
    owner = user("viewer")
    other = user("viewer")

    {:ok, note} =
      Hub.save(owner.id, nil, %{
        "kind" => "note",
        "title" => "Sahip notu",
        "body" => "gizli",
        "status" => "open"
      })

    assert Hub.get(other.id, note.id) == nil

    assert {:error, :not_found} =
             Hub.save(other.id, note.id, %{
               "kind" => "note",
               "title" => "Calindi",
               "body" => "degisti",
               "status" => "open"
             })

    assert Hub.get(owner.id, note.id).title == "Sahip notu"
  end
end
