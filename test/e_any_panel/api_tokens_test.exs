defmodule EAnyPanel.ApiTokensTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.{Accounts, ApiTokens}

  test "stores only a hash and rejects a revoked token" do
    user =
      Accounts.create_user!(%{
        email: "api#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, token, raw} = ApiTokens.create(user.id, %{"name" => "Asistan"})
    assert String.starts_with?(raw, "eany_")
    assert token.token_hash == ApiTokens.hash(raw)
    refute token.token_hash == raw

    assert {:ok, verified, _} = ApiTokens.verify(raw)
    assert verified.id == user.id

    {:ok, _} = ApiTokens.revoke(user.id, token.id)
    assert :error = ApiTokens.verify(raw)
    assert :error = ApiTokens.verify("eany_nope")
  end
end
