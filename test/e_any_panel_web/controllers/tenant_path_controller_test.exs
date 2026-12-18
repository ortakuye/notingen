defmodule EAnyPanelWeb.TenantPathControllerTest do
  use EAnyPanelWeb.ConnCase, async: true

  alias EAnyPanel.Accounts

  test "path-mode slug redirects guests to login", %{conn: conn} do
    {:ok, %{user: _user, tenant: tenant}} =
      Accounts.register_user(
        %{"email" => "pathhost@ornek.com", "password" => "SuperSecret123!"},
        %{"slug" => "pathhost", "url_mode" => "path", "name" => "Path"}
      )

    assert tenant.url_mode == "path"

    conn = get(conn, "/pathhost")
    assert redirected_to(conn) == "/login"
  end

  test "subdomain-mode slug is not a path route", %{conn: conn} do
    {:ok, _} =
      Accounts.register_user(
        %{"email" => "subhost@ornek.com", "password" => "SuperSecret123!"},
        %{"slug" => "subhost", "url_mode" => "subdomain", "name" => "Sub"}
      )

    conn = get(conn, "/subhost")
    assert conn.status == 404
  end

  test "unknown slug is 404", %{conn: conn} do
    conn = get(conn, "/bilinmeyen-slug-xyz")
    assert conn.status == 404
  end
end
