defmodule EAnyPanelWeb.LegacyRedirectTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.Accounts

  defp admin_conn(conn) do
    user =
      Accounts.create_user!(%{
        email: "leg#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    Plug.Test.init_test_session(conn, %{user_id: user.id})
  end

  test "legacy personal routes redirect into NOTINGEN", %{conn: conn} do
    conn = admin_conn(conn)

    assert redirected_to(get(conn, "/admin/shopping")) == "/admin/notingen?view=shopping"
    assert redirected_to(get(conn, "/admin/reminders")) == "/admin/notingen?view=todos"
    assert redirected_to(get(conn, "/admin/lists")) == "/admin/notingen?view=todos"
    assert redirected_to(get(conn, "/admin/bookmarks")) == "/admin/notingen?view=links"
    assert redirected_to(get(conn, "/admin/documents")) == "/admin/notingen"
    assert redirected_to(get(conn, "/admin/notingen/alan")) == "/admin/notingen"
    assert redirected_to(get(conn, "/admin")) == "/admin/notingen"

    path = redirected_to(get(conn, "/admin/prices?url=https://x.example/p&title=X"))
    assert path =~ "/admin/notingen"
    assert path =~ "view=prices"
    assert path =~ "url="
  end
end
