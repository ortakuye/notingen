defmodule EAnyPanelWeb.DashboardLiveRoleTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias EAnyPanel.Accounts

  defp create_user(role, tabs) do
    Accounts.create_user!(%{
      email: "roleview_#{System.unique_integer([:positive])}@test.local",
      password: "TestSifre123!",
      role: role,
      allowed_tabs: tabs
    })
  end

  test "viewer cannot open the dashboard", %{conn: conn} do
    user = create_user("viewer", "[]")
    conn = log_in_user(conn, user)

    assert {:error, {:redirect, %{to: "/admin/notingen"}}} =
             live(conn, "/admin/dashboard")
  end

  test "manager cannot open the dashboard", %{conn: conn} do
    user = create_user("manager", ~s(["activity","proxy_hosts"]))
    conn = log_in_user(conn, user)

    assert {:error, {:redirect, %{to: "/admin/notingen"}}} =
             live(conn, "/admin/dashboard")
  end

  test "admin sees ops tabs only", %{conn: conn} do
    user = create_user("admin", "[]")
    conn = log_in_user(conn, user)
    {:ok, view, html} = live(conn, "/admin/dashboard")
    assert has_element?(view, "#ops-tab-proxy_hosts")
    assert has_element?(view, "#ops-tab-users")
    assert has_element?(view, "#ops-tab-activity")
    assert has_element?(view, "#ops-tab-settings")
    refute html =~ ~s(href="/admin/dashboard?tab=landing")
    refute html =~ ~s(href="/admin/dashboard?tab=secrets")
    refute html =~ ~s(href="/admin/dashboard?tab=notes")
  end

  defp log_in_user(conn, user) do
    conn
    |> Plug.Test.init_test_session(%{})
    |> Plug.Conn.put_session(:user_id, user.id)
  end
end
