defmodule EAnyPanel.CapabilitiesTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities}

  defp user! do
    Accounts.create_user!(%{
      email: "cap#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "catalog lists opt-in modules default off" do
    user = user!()
    items = Capabilities.list_for(user.id)
    ids = Enum.map(items, & &1.id)

    assert ids ==
             ~w(live_triggers guest_approvals erp_webhooks emergency_vault nodeingen_proofs skill_path akis)

    assert Enum.all?(items, &(&1.status == "off"))
    refute Capabilities.enabled?(user.id, "guest_approvals")
    refute Capabilities.enabled?(user.id, "skill_path")
    refute Capabilities.enabled?(user.id, "akis")
  end

  test "enable and disable a module" do
    user = user!()
    assert {:ok, _} = Capabilities.enable(user.id, "live_triggers")
    assert Capabilities.enabled?(user.id, "live_triggers")
    assert {:ok, _} = Capabilities.disable(user.id, "live_triggers")
    refute Capabilities.enabled?(user.id, "live_triggers")
  end

  test "unknown module is rejected" do
    user = user!()
    assert {:error, :unknown_capability} = Capabilities.enable(user.id, "nope")
  end
end
