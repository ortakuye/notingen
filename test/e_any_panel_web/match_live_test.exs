defmodule EAnyPanelWeb.MatchLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.Accounts

  test "closed discoverability shows match-closed banner", %{conn: conn} do
    user =
      Accounts.create_user!(%{
        email: "match#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _html} = live(conn, ~p"/admin/match")

    assert has_element?(view, "#match-home")
    assert has_element?(view, "#match-profile-form")
    assert has_element?(view, "#match-closed")
  end
end
