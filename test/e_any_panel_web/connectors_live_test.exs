defmodule EAnyPanelWeb.ConnectorsLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.Accounts

  defp login(conn) do
    user =
      Accounts.create_user!(%{
        email: "conn#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_id, user.id)
    |> then(&{&1, user})
  end

  test "baglantilar shows core on and optional bagla", %{conn: conn} do
    {conn, _user} = login(conn)
    {:ok, view, _html} = live(conn, ~p"/admin/notingen/baglantilar")

    assert has_element?(view, "#connectors-page")
    assert has_element?(view, "#chatgpt-mcp-connect")
    assert has_element?(view, "#mcp-server-url")
    assert has_element?(view, "#connector-notes")
    assert has_element?(view, "#connector-messaging")
    assert has_element?(view, "#connector-chatgpt")
    assert has_element?(view, "#connector-toggle-chatgpt")

    view |> element("#connector-toggle-chatgpt") |> render_click()
    assert has_element?(view, "#connector-toggle-chatgpt", "On")
  end

  test "connectors page follows Turkish locale", %{conn: conn} do
    {conn, user} = login(conn)
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id, locale: "tr"})
    {:ok, view, html} = live(conn, ~p"/admin/notingen/baglantilar")

    assert html =~ "Bağla"
    assert has_element?(view, "#connector-toggle-chatgpt", "Bağla")
  end
end
