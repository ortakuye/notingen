defmodule EAnyPanel.Accounts.GuestTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.Accounts
  alias EAnyPanel.Hub

  test "create_guest_user then claim keeps hub data under same user id" do
    assert {:ok, guest} = Accounts.create_guest_user()
    assert guest.guest
    assert guest.role == "viewer"
    refute Accounts.admin?(guest)
    assert String.ends_with?(guest.email, "@guest.notingen.local")
    assert is_binary(guest.display_name)
    refute guest.display_name =~ ~r/guest/i
    refute guest.display_name =~ ~r/\d{3,}/
    assert Accounts.display_label(guest) == guest.display_name

    assert {:ok, _entry} =
             Hub.save(guest.id, nil, %{
               "kind" => "note",
               "title" => "Deneme not",
               "body" => "merhaba"
             })

    assert {:ok, claimed} =
             Accounts.claim_guest_user(guest, %{
               "username" => "ada",
               "email" => "ada@example.com",
               "password" => "Secret123!"
             })

    refute claimed.guest
    assert claimed.role == "viewer"
    refute Accounts.admin?(claimed)
    assert claimed.username == "ada"
    assert claimed.email == "ada@example.com"
    assert length(Hub.list(claimed.id, "note", "", "")) >= 1

    assert :error =
             Accounts.authenticate_by_email_and_password(
               "guest-x@guest.notingen.local",
               "whatever"
             )

    assert {:ok, _} = Accounts.authenticate_by_email_and_password("ada@example.com", "Secret123!")
  end

  test "guest passwords cannot authenticate" do
    assert {:ok, guest} = Accounts.create_guest_user()
    assert :error = Accounts.authenticate_by_email_and_password(guest.email, "anything")
  end
end
