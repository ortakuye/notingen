defmodule EAnyPanel.Accounts.OAuthTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.Accounts
  alias EAnyPanel.Accounts.UserIdentity

  test "upsert_from_oauth creates a viewer and links identity" do
    assert {:ok, user} =
             Accounts.upsert_from_oauth("google", %{
               "sub" => "google-sub-1",
               "email" => "oauth1@example.com",
               "name" => "OAuth One"
             })

    assert user.email == "oauth1@example.com"
    assert user.guest == false
    assert user.role == "viewer"
    assert is_nil(user.hashed_password) or user.hashed_password == ""

    assert %UserIdentity{provider: "google", uid: "google-sub-1"} =
             Accounts.get_identity("google", "google-sub-1")
  end

  test "upsert_from_oauth reuses identity and email match" do
    {:ok, first} =
      Accounts.upsert_from_oauth("github", %{
        "sub" => "gh-1",
        "email" => "same@example.com"
      })

    assert {:ok, again} =
             Accounts.upsert_from_oauth("github", %{
               "sub" => "gh-1",
               "email" => "same@example.com"
             })

    assert again.id == first.id

    assert {:ok, linked} =
             Accounts.upsert_from_oauth("google", %{
               "sub" => "google-2",
               "email" => "same@example.com"
             })

    assert linked.id == first.id
    assert Accounts.get_identity("google", "google-2").user_id == first.id
  end

  test "upsert_from_oauth claims a guest session" do
    {:ok, guest} = Accounts.create_guest_user()

    assert {:ok, claimed} =
             Accounts.upsert_from_oauth(
               "microsoft",
               %{"sub" => "ms-1", "email" => "guest-claim@example.com", "name" => "Guest Claim"},
               guest: guest
             )

    assert claimed.id == guest.id
    assert claimed.guest == false
    assert claimed.email == "guest-claim@example.com"
    assert Accounts.get_identity("microsoft", "ms-1").user_id == claimed.id
  end

  test "upsert_from_oauth requires email and uid" do
    assert {:error, :missing_uid} =
             Accounts.upsert_from_oauth("google", %{"email" => "x@example.com"})

    assert {:error, :missing_email} =
             Accounts.upsert_from_oauth("google", %{"sub" => "no-email"})
  end
end
