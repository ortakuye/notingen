defmodule EAnyPanel.ErpWebhooksTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, ErpWebhooks, VaultRequests}
  alias EAnyPanel.VaultRequests.ApprovalPin

  defp user! do
    Accounts.create_user!(%{
      email: "erp#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "requires capability and idempotency" do
    user = user!()

    assert {:error, :capability_disabled} =
             ErpWebhooks.create(user.id, %{"title" => "F110", "idempotency_key" => "k1"})

    Capabilities.enable(user.id, "erp_webhooks")
    assert {:error, :missing_idempotency_key} = ErpWebhooks.create(user.id, %{"title" => "F110"})
  end

  test "creates N-of-M approval and deduplicates idempotency_key" do
    owner = user!()
    peer = user!()
    Capabilities.enable(owner.id, "erp_webhooks")

    attrs = %{
      "source" => "bank",
      "external_ref" => "PAY-1",
      "idempotency_key" => "pay-1",
      "title" => "Havale",
      "summary" => "F110",
      "amount" => "10.00",
      "currency" => "TRY",
      "required_approvals" => 2,
      "approver_ids" => [peer.id]
    }

    assert {:ok, first, :created} = ErpWebhooks.create(owner.id, attrs)
    assert first.required_approvals == 2
    assert first.vault_request_id
    assert first.proof.payload_hash

    assert {:ok, second, :duplicate} = ErpWebhooks.create(owner.id, attrs)
    assert second.id == first.id

    {:ok, req} = VaultRequests.get(owner.id, first.vault_request_id)
    assert req.source_system == "bank"
    assert req.item_kind == "approval"
  end

  test "SAP source stores structured fields and enriches the approval card" do
    owner = user!()
    Capabilities.enable(owner.id, "erp_webhooks")

    assert {:ok, env, :created} =
             ErpWebhooks.create(owner.id, %{
               "source" => "sap",
               "idempotency_key" => "f110-1000-20261220-TEST1",
               "amount" => "12500.00",
               "currency" => "TRY",
               "bukrs" => "1000",
               "laufd" => "20261220",
               "laufi" => "TEST1",
               "tcode" => "F110",
               "vendor_code" => "V1000",
               "iban" => "TR000000000000000000000000"
             })

    assert env.source == "sap"
    assert env.sap["bukrs"] == "1000"
    assert env.sap["tcode"] == "F110"
    assert env.sap["laufi"] == "TEST1"

    {:ok, req} = VaultRequests.get(owner.id, env.vault_request_id)
    card = VaultRequests.public(req)
    assert card.sap["bukrs"] == "1000"
    assert card.sap["tcode"] == "F110"
    assert card.amount == "12500.00"
  end

  test "approval decision signs proof and marks envelope approved" do
    owner = user!()
    Capabilities.enable(owner.id, "erp_webhooks")
    ApprovalPin.set(owner.id, "2468")

    {:ok, env, :created} =
      ErpWebhooks.create(owner.id, %{
        "source" => "erp",
        "idempotency_key" => "f110-9",
        "title" => "Ödeme koşusu",
        "required_approvals" => 1
      })

    assert {:ok, _} = VaultRequests.approve(owner.id, env.vault_request_id, "2468", :once)
    {:ok, refreshed} = ErpWebhooks.get(owner.id, env.id)
    assert refreshed.status == "approved"
  end
end
