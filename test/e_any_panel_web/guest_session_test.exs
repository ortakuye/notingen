defmodule EAnyPanelWeb.GuestSessionTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.Accounts

  test "GET /session/guest creates session and opens notes", %{conn: conn} do
    conn = get(conn, ~p"/session/guest")
    assert redirected_to(conn) == "/admin/notingen"
    assert get_session(conn, :user_id)

    user = Accounts.get_user(get_session(conn, :user_id))
    assert user.guest

    conn = recycle(conn) |> Plug.Test.init_test_session(%{user_id: user.id})
    {:ok, view, _html} = live(conn, ~p"/admin/notingen")
    assert has_element?(view, "#guest-claim-banner")
    assert has_element?(view, "#guest-claim-cta", "Hesabı kaydet")
  end

  test "claim form converts guest and keeps access", %{conn: conn} do
    {:ok, guest} = Accounts.create_guest_user()

    conn = Plug.Test.init_test_session(conn, %{user_id: guest.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/hesap")
    assert has_element?(view, "#claim-form")

    view
    |> form("#claim-form",
      claim: %{
        username: "denemeuser",
        email: "denemeuser@example.com",
        password: "Secret123!"
      }
    )
    |> render_submit()

    {path, _flash} = assert_redirect(view)
    assert String.starts_with?(path, "/session/create?token=")
  end
end
