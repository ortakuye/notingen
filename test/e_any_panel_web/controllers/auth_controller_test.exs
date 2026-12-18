defmodule EAnyPanelWeb.AuthControllerTest do
  use EAnyPanelWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "GET /auth/unknown redirects to login", %{conn: conn} do
    conn = get(conn, ~p"/auth/unknown")
    assert redirected_to(conn) == "/login"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "Unknown"
  end

  test "GET /auth/chatgpt is coming soon", %{conn: conn} do
    conn = get(conn, ~p"/auth/chatgpt")
    assert redirected_to(conn) == "/login"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "coming soon"
  end

  test "GET /auth/google without credentials redirects", %{conn: conn} do
    System.delete_env("GOOGLE_CLIENT_ID")
    System.delete_env("GOOGLE_CLIENT_SECRET")

    conn = get(conn, ~p"/auth/google")
    assert redirected_to(conn) == "/login"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "not configured"
  end

  test "login page lists coming-soon OAuth providers", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/login")
    assert has_element?(view, "#oauth-soon-chatgpt")
    assert has_element?(view, "#oauth-soon-claude")
    assert has_element?(view, "#oauth-soon-grok")
  end
end
