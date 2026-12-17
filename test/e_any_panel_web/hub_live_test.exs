defmodule EAnyPanelWeb.HubLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, Hub}

  defp user(role) do
    Accounts.create_user!(%{
      email: "hub#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: role
    })
  end

  test "eski alan redirects into NOTINGEN home", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    assert redirected_to(get(conn, "/admin/notingen/alan")) == "/admin/notingen"
  end

  test "hub context still saves notes (data preserved)", %{conn: conn} do
    _ = conn
    admin = user("admin")

    {:ok, entry} =
      Hub.save(admin.id, nil, %{
        "kind" => "note",
        "title" => "Note",
        "body" => "# Test",
        "status" => "open"
      })

    assert [%{id: id, title: "Note"}] = Hub.list(admin.id, "note", "", "")
    assert id == entry.id

    {:ok, updated} =
      Hub.save(admin.id, entry.id, %{
        "kind" => "note",
        "title" => "Changed",
        "body" => "Revised",
        "status" => "open"
      })

    assert updated.title == "Changed"
    refute Hub.list(admin.id, "note", "", "") == []
  end

  test "non-admin cannot use hub save for foreign data", %{conn: conn} do
    _ = conn
    admin = user("admin")
    viewer = user("viewer")

    {:ok, entry} =
      Hub.save(admin.id, nil, %{
        "kind" => "note",
        "title" => "Secret",
        "body" => "x",
        "status" => "open"
      })

    assert_raise Ecto.NoResultsError, fn ->
      Hub.get!(viewer.id, entry.id)
    end
  end
end
