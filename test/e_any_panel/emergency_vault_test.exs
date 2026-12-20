defmodule EAnyPanel.EmergencyVaultTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, EmergencyVault, PersonalPasswords}

  defp user!(prefix) do
    Accounts.create_user!(%{
      email: "#{prefix}#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "rule stores trustees and recovery never returns secrets" do
    owner = user!("own")
    a = user!("ta")
    b = user!("tb")
    Capabilities.enable(owner.id, "emergency_vault")

    {:ok, _} =
      PersonalPasswords.create(owner.id, %{
        "title" => "Banka",
        "username" => "u",
        "password" => "super-secret-value"
      })

    assert {:ok, rule} =
             EmergencyVault.create_rule(owner.id, %{
               "label" => "Miras",
               "required_approvals" => 2,
               "approver_ids" => [a.id, b.id],
               "inactivity_days" => 30
             })

    assert length(rule.trustees) == 2
    assert {:error, :locked} = EmergencyVault.recovery_inventory(a.id, rule.id)

    # Force unlocked for inventory check without leaking secrets.
    {:ok, _} = EmergencyVault.request_unlock(owner.id, rule.id)
    rule_row = EAnyPanel.Repo.get!(EAnyPanel.EmergencyVault.Rule, rule.id)

    rule_row
    |> EAnyPanel.EmergencyVault.Rule.changeset(%{status: "unlocked"})
    |> EAnyPanel.Repo.update!()

    assert {:ok, inv} = EmergencyVault.recovery_inventory(a.id, rule.id)
    assert inv.secrets == :withheld
    refute inspect(inv) =~ "super-secret-value"
    assert Enum.any?(inv.items, &(&1.title == "Banka"))
  end
end
