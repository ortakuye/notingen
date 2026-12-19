defmodule EAnyPanelWeb.SessionLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.Accounts

  test "login accepts capitalized email and keeps failure reason out of the UI", %{conn: conn} do
    Accounts.create_user!(%{
      email: "mobile@example.com",
      password: "20911980",
      role: "admin"
    })

    {:ok, view, _} = live(conn, "/login")

    assert {:error, {:live_redirect, %{to: to}}} =
             view
             |> form("#login-form", %{email: "Mobile@Example.com", password: "20911980"})
             |> render_submit()

    assert to =~ "/session/create?token="

    {:ok, view, _html} = live(conn, "/login")

    html =
      view
      |> form("#login-form", %{email: "mobile@example.com", password: "wrong-pass"})
      |> render_submit()

    assert html =~ "Invalid email or password."
    refute html =~ "bad_password"
    refute html =~ "unknown_email"
  end
end
