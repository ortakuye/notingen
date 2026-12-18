defmodule EAnyPanelWeb.DashboardLiveEnhancementsTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias EAnyPanel.Accounts

  defp create_admin(conn) do
    user =
      Accounts.create_user!(%{
        email: "enhance_#{System.unique_integer([:positive])}@test.local",
        password: "TestSifre123!",
        role: "admin",
        allowed_tabs: "[]"
      })

    conn = log_in_user(conn, user)
    {conn, user}
  end

  test "admin ops home links Bitwarden and passwords, not legacy notes/tools tabs",
       %{conn: conn} do
    {conn, _user} = create_admin(conn)

    {:ok, view, html} = live(conn, "/admin/dashboard")

    assert has_element?(view, "#ops-go-passwords")
    assert has_element?(view, "#bitwarden-vault-link")
    assert html =~ "vault.e-any.online"
    refute html =~ ~s(href="/admin/dashboard?tab=notes")
    refute html =~ ~s(href="/admin/dashboard?tab=tools")
    refute html =~ ~s(href="/admin/dashboard?tab=secrets")
    refute html =~ "Yeni Secret"
    refute has_element?(view, "#side-documents")
  end

  test "removed secrets tab navigates to passwords page", %{conn: conn} do
    {conn, _user} = create_admin(conn)

    assert {:error, {:live_redirect, %{to: "/admin/passwords"}}} =
             live(conn, "/admin/dashboard?tab=secrets")
  end

  defp log_in_user(conn, user) do
    conn
    |> Plug.Test.init_test_session(%{})
    |> Plug.Conn.put_session(:user_id, user.id)
  end
end
