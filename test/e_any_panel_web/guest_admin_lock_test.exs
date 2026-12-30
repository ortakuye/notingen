defmodule EAnyPanelWeb.GuestAdminLockTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.Accounts

  test "guest notes work, profile shows friendly name, admin nav is hidden", %{conn: conn} do
    {:ok, guest} = Accounts.create_guest_user()
    conn = Plug.Test.init_test_session(conn, %{user_id: guest.id})

    {:ok, notes, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(notes, "#notes-home")
    refute has_element?(notes, "#more-admin")
    refute has_element?(notes, "#desktop-nav-admin")

    {:ok, profile, _} = live(conn, ~p"/admin/profile")
    assert has_element?(profile, "#profile-display-name", guest.display_name)
    refute render(profile) =~ guest.email
    assert has_element?(profile, "#profile-guest-name-form")

    profile
    |> form("#profile-guest-name-form", guest_name: %{display_name: "Sakin Deniz"})
    |> render_submit()

    assert has_element?(profile, "#profile-display-name", "Sakin Deniz")
  end

  test "guest cannot open ops dashboard", %{conn: conn} do
    {:ok, guest} = Accounts.create_guest_user()
    conn = Plug.Test.init_test_session(conn, %{user_id: guest.id})

    assert {:error, {:redirect, %{to: "/admin/notingen"}}} =
             live(conn, ~p"/admin/dashboard")
  end

  test "forged guest admin session is still blocked from dashboard", %{conn: conn} do
    {:ok, guest} = Accounts.create_guest_user()

    {:ok, forged} =
      guest
      |> Ecto.Changeset.change(%{role: "admin"})
      |> EAnyPanel.Repo.update()

    conn = Plug.Test.init_test_session(conn, %{user_id: forged.id})

    assert {:error, {:redirect, %{to: "/admin/notingen"}}} =
             live(conn, ~p"/admin/dashboard")
  end

  test "claimed member cannot open dashboard", %{conn: conn} do
    {:ok, guest} = Accounts.create_guest_user()

    {:ok, claimed} =
      Accounts.claim_guest_user(guest, %{
        "username" => "uyeweb#{System.unique_integer([:positive])}",
        "email" => "uyeweb#{System.unique_integer([:positive])}@example.com",
        "password" => "Secret123!"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: claimed.id})

    assert {:error, {:redirect, %{to: "/admin/notingen"}}} =
             live(conn, ~p"/admin/dashboard")
  end

  test "registered admin can open dashboard", %{conn: conn} do
    admin =
      Accounts.create_user!(%{
        email: "adminweb#{System.unique_integer([:positive])}@example.com",
        password: "Secret123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, ~p"/admin/dashboard")
    assert has_element?(view, "#ops-home")
    assert has_element?(view, "#ops-account")
  end

  test "require_registered_admin plug redirects guests", %{conn: conn} do
    {:ok, guest} = Accounts.create_guest_user()

    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: guest.id})
      |> Phoenix.Controller.fetch_flash([])
      |> EAnyPanelWeb.UserAuth.fetch_current_user([])
      |> EAnyPanelWeb.UserAuth.require_registered_admin([])

    assert conn.halted
    assert redirected_to(conn) == "/admin/notingen"
  end
end
