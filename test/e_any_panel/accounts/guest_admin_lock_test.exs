defmodule EAnyPanel.Accounts.GuestAdminLockTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.Accounts
  alias EAnyPanel.Accounts.User
  alias EAnyPanel.Repo

  test "guest changeset never stores admin role" do
    {:ok, guest} = Accounts.create_guest_user()
    assert guest.guest
    assert guest.role == "viewer"
    refute Accounts.admin?(guest)
    assert Accounts.personal_workspace?(guest)
  end

  test "creating a guest admin through the user changeset is rejected" do
    changeset =
      User.changeset(%User{}, %{
        email: "guest-admin@guest.notingen.local",
        password: "Secret123!",
        guest: true,
        role: "admin"
      })

    refute changeset.valid?
    assert %{role: [_ | _]} = errors_on(changeset)
  end

  test "guest cannot be promoted to admin while still a guest" do
    {:ok, guest} = Accounts.create_guest_user()

    assert {:error, :guest_cannot_be_admin} =
             Accounts.update_user_roles(guest, %{role: "admin", allowed_tabs: "[]"})

    reloaded = Accounts.get_user(guest.id)
    assert reloaded.role == "viewer"
    refute Accounts.admin?(reloaded)
  end

  test "forged guest admin flag still fails admin? and tab checks" do
    {:ok, guest} = Accounts.create_guest_user()

    {:ok, forged} =
      guest
      |> Ecto.Changeset.change(%{role: "admin"})
      |> Repo.update()

    assert forged.guest
    assert forged.role == "admin"
    refute Accounts.admin?(forged)
    refute Accounts.can_access_tab?(forged, "users")
    refute Accounts.can_access_tab?(forged, "secrets")
  end

  test "claimed member stays an ordinary user" do
    {:ok, guest} = Accounts.create_guest_user()

    {:ok, claimed} =
      Accounts.claim_guest_user(guest, %{
        "username" => "uye#{System.unique_integer([:positive])}",
        "email" => "uye#{System.unique_integer([:positive])}@example.com",
        "password" => "Secret123!"
      })

    refute claimed.guest
    assert claimed.role == "viewer"
    refute Accounts.admin?(claimed)
    refute Accounts.can_access_tab?(claimed, "users")
  end

  test "guest can override display name" do
    {:ok, guest} = Accounts.create_guest_user()
    assert {:ok, updated} = Accounts.update_guest_display_name(guest, "Deniz Yildizi")
    assert updated.display_name == "Deniz Yildizi"
    assert Accounts.display_label(updated) == "Deniz Yildizi"
  end

  test "setup ignores guest-only databases" do
    {:ok, _guest} = Accounts.create_guest_user()
    assert Accounts.registered_user_count() == 0
    assert Accounts.setup_needed?()
  end
end
