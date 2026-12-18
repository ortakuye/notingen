defmodule EAnyPanelWeb.DashboardLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  test "ops dashboard uses NOTINGEN shell with NPM tabs", %{conn: conn} do
    user =
      EAnyPanel.Accounts.create_user!(%{
        email: "dash@e-any.online",
        password: "SuperSecret123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, view, html} = live(conn, ~p"/admin/dashboard?tab=proxy_hosts")

    assert has_element?(view, "#ops-tabs")
    assert has_element?(view, "#ops-tab-proxy_hosts")
    assert has_element?(view, "#ops-refresh")
    assert has_element?(view, "#ops-account")
    assert has_element?(view, "#desktop-nav-admin")
    assert html =~ "Proxy"
    assert html =~ "Access"
    assert html =~ "Sertifikalar"
    assert html =~ "Kullanıcılar"
    assert html =~ "Audit"
    assert html =~ "Ayarlar"
    assert html =~ "Giriş yapan"
    refute html =~ "Landing"
    refute html =~ "side-documents"
    refute html =~ ~s(href="/admin/dashboard?tab=notes")
    refute html =~ ~s(href="/admin/dashboard?tab=secrets")
    refute html =~ "Parolalar"
    refute html =~ "Ops panel"
  end

  test "dashboard home shows ops shortcuts into NOTINGEN design", %{conn: conn} do
    user =
      EAnyPanel.Accounts.create_user!(%{
        email: "dash2@e-any.online",
        password: "SuperSecret123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, view, _html} = live(conn, ~p"/admin/dashboard")

    assert has_element?(view, "#ops-home")
    assert has_element?(view, "#ops-go-notingen")
    assert has_element?(view, "#ops-go-sunucular")
    assert has_element?(view, "#ops-go-passwords")
    assert has_element?(view, "#bitwarden-vault-link")
    refute has_element?(view, "#proxy-hosts-grid")
    assert has_element?(view, "#ops-refresh")
  end

  test "legacy personal tabs redirect into NOTINGEN routes", %{conn: conn} do
    user =
      EAnyPanel.Accounts.create_user!(%{
        email: "dash3@e-any.online",
        password: "SuperSecret123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    assert {:error, {:live_redirect, %{to: "/admin/passwords"}}} =
             live(conn, ~p"/admin/dashboard?tab=secrets")

    assert {:error, {:live_redirect, %{to: "/admin/notingen"}}} =
             live(log_in(user), ~p"/admin/dashboard?tab=notes")

    assert {:error, {:live_redirect, %{to: "/admin/notingen?view=links"}}} =
             live(log_in(user), ~p"/admin/dashboard?tab=bookmarks")
  end

  defp log_in(user) do
    build_conn()
    |> Plug.Test.init_test_session(%{user_id: user.id})
  end
end
