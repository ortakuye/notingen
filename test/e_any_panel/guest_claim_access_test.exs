defmodule EAnyPanel.GuestClaimAccessTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.Accounts

  test "claiming a guest creates an ordinary user, not an admin" do
    {:ok, guest} = Accounts.create_guest_user()
    assert guest.guest
    refute Accounts.admin?(guest)

    assert {:ok, claimed} =
             Accounts.claim_guest_user(guest, %{
               "email" => "uye#{System.unique_integer([:positive])}@example.com",
               "username" => "uye#{System.unique_integer([:positive])}",
               "password" => "Testing123!"
             })

    refute claimed.guest
    assert claimed.role == "viewer"
    refute Accounts.admin?(claimed)
    assert Accounts.personal_workspace?(claimed)
  end

  test "oauth claim does not promote a guest to admin" do
    {:ok, guest} = Accounts.create_guest_user()

    assert {:ok, user} =
             Accounts.upsert_from_oauth(
               "google",
               %{
                 "sub" => "sub-#{System.unique_integer([:positive])}",
                 "email" => "oauth#{System.unique_integer([:positive])}@example.com"
               },
               guest: guest
             )

    refute user.guest
    assert user.role == "viewer"
    refute Accounts.admin?(user)
  end

  test "self-serve registration stays a viewer even if admin is requested" do
    assert {:ok, %{user: user}} =
             Accounts.register_user(%{
               "email" => "kayit#{System.unique_integer([:positive])}@example.com",
               "password" => "Testing123!",
               "role" => "admin"
             })

    assert user.role == "viewer"
    refute Accounts.admin?(user)
  end

  test "explicit admin creation remains the bootstrap path" do
    user =
      Accounts.create_user!(%{
        email: "bootstrap#{System.unique_integer([:positive])}@example.com",
        password: "Testing123!",
        role: "admin"
      })

    assert Accounts.admin?(user)
  end
end
