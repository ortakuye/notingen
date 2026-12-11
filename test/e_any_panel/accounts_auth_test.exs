defmodule EAnyPanel.AccountsAuthTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.Accounts

  setup do
    user =
      Accounts.create_user!(%{
        email: "Owner@Example.com",
        password: "Secret123!",
        role: "admin"
      })

    %{user: user}
  end

  test "stores emails trimmed and lowercased", %{user: user} do
    assert user.email == "owner@example.com"
  end

  test "email lookup ignores case and surrounding spaces", %{user: user} do
    assert Accounts.get_user_by_email("  OWNER@example.com ").id == user.id
    assert Accounts.get_user_by_email!("Owner@Example.com").id == user.id
  end

  test "authentication accepts case-shifted email and fullwidth password digits" do
    Accounts.create_user!(%{
      email: "digits@example.com",
      password: "20911980",
      role: "admin"
    })

    assert {:ok, %{email: "digits@example.com"}} =
             Accounts.authenticate_by_email_and_password("  Digits@Example.com ", "20911980")

    fullwidth = "２０９１１９８０"

    assert String.length(fullwidth) == 8
    assert fullwidth != "20911980"

    assert {:ok, %{email: "digits@example.com"}} =
             Accounts.authenticate_by_email_and_password("digits@example.com", fullwidth)
  end

  test "unknown email and wrong password both fail" do
    assert Accounts.authenticate_by_email_and_password("missing@example.com", "Secret123!") ==
             :error

    assert Accounts.authenticate_by_email_and_password("owner@example.com", "wrong") == :error
  end
end
