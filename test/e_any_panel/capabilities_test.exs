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
             ~w(live_triggers guest_approvals erp_webhooks emergency_vault nodeingen_proofs skill_path akis blog sources)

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

  test "enabled modules expose dynamic main-nav items" do
    user = user!()
    assert Capabilities.enabled_nav_items(user.id) == []

    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    ids = Enum.map(Capabilities.enabled_nav_items(user.id), & &1.id)
    assert "football" in ids
    assert "fitness" in ids
    refute "chess" in ids
    refute "akis" in ids

    {:ok, _} = Capabilities.enable(user.id, "akis")
    {:ok, _} = Capabilities.enable(user.id, "erp_webhooks")
    items = Capabilities.enabled_nav_items(user.id)
    ids = Enum.map(items, & &1.id)
    assert "akis" in ids
    assert "erp_webhooks" in ids
    assert Enum.find(items, &(&1.id == "football")).href =~ "pack=football"
    assert Enum.find(items, &(&1.id == "erp_webhooks")).href == "/admin/notingen/moduller"

    {:ok, _} = Capabilities.disable(user.id, "skill_path")
    ids = Enum.map(Capabilities.enabled_nav_items(user.id), & &1.id)
    refute "football" in ids
    refute "fitness" in ids
    assert "akis" in ids
  end
end
