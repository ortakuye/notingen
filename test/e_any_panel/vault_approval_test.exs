defmodule EAnyPanel.VaultApprovalTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, PersonalPasswords, VaultRequests}
  alias EAnyPanel.VaultRequests.ApprovalPin

  defp user! do
    Accounts.create_user!(%{
      email: "vault#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  setup do
    u = user!()

    {:ok, pw} =
      PersonalPasswords.create(u.id, %{
        "title" => "Mail SMTP",
        "password" => "S3cret-VALUE",
        "username" => "a@b.c"
      })

    %{user: u, pw: pw}
  end

  test "vault_request response never contains the secret", %{user: u} do
    assert {:ok, req} =
             VaultRequests.create(
               u.id,
               %{
                 "item" => "Mail",
                 "purpose" => "send mail",
                 "scope" => "use",
                 "target" => "https://smtp.example/send",
                 "ttl" => 120
               },
               %{"agent_name" => "claude-bot", "token_prefix" => "eany_test"}
             )

    blob = inspect(req)
    refute blob =~ "S3cret-VALUE"
    assert req.status == "pending"
    assert req.delivery_mode == "brokered"
    assert req.agent_name == "claude-bot"
  end

  test "approval required; brokered grant single-use and revoke", %{user: u} do
    {:ok, req} =
      VaultRequests.create(u.id, %{"item" => "Mail", "purpose" => "api", "scope" => "use"}, %{
        "agent_name" => "gpt"
      })

    assert {:error, _} = VaultRequests.broker_http(u.id, "bad", %{url: "https://example.com"})

    assert {:ok, approved} =
             VaultRequests.approve(u.id, req.id, "1234", :once, %{"device_confirmed" => true})

    assert approved[:delivery] == "brokered" or approved["delivery"] == "brokered"
    grant = approved[:grant_token] || approved["grant_token"]
    assert is_binary(grant)
    refute inspect(approved) =~ "S3cret-VALUE"

    # Revoke clears grant hash — subsequent broker must fail without ever seeing the secret.
    assert {:ok, _} = VaultRequests.revoke(u.id, req.id)

    assert {:error, :invalid_grant} =
             VaultRequests.broker_http(u.id, grant, %{url: "https://example.com"})
  end

  test "TTL expiry marks pending expired", %{user: u} do
    {:ok, req} =
      VaultRequests.create(u.id, %{"item" => "Mail", "purpose" => "x", "ttl" => 30}, %{
        "agent_name" => "x"
      })

    req =
      req.id
      |> then(&EAnyPanel.Repo.get!(VaultRequests.Request, &1))
      |> Ecto.Changeset.change(
        expires_at: DateTime.add(DateTime.utc_now(), -10, :second) |> DateTime.truncate(:second)
      )
      |> EAnyPanel.Repo.update!()

    {:ok, got} = VaultRequests.get(u.id, req.id)
    assert got.status == "expired"
  end

  test "sealed reveal requires agent key and does not echo password", %{user: u} do
    key = :crypto.strong_rand_bytes(32) |> Base.encode64()

    {:ok, req} =
      VaultRequests.create(
        u.id,
        %{
          "item" => "Mail",
          "scope" => "reveal",
          "purpose" => "local env",
          "agent_public_key" => key,
          "delivery_mode" => "sealed"
        },
        %{"agent_name" => "opencode"}
      )

    assert {:ok, approved} =
             VaultRequests.approve(u.id, req.id, "9999", :once, %{"device_confirmed" => true})

    assert (approved[:delivery] || approved["delivery"]) == "sealed"
    sealed = approved[:sealed] || approved["sealed"]
    assert is_binary(sealed)
    refute Base.decode64!(sealed) |> inspect() =~ "S3cret"
    refute inspect(approved) =~ "S3cret-VALUE"
  end

  test "external content flag preserved", %{user: u} do
    {:ok, req} =
      VaultRequests.create(
        u.id,
        %{"item" => "Mail", "purpose" => "from page", "from_external_content" => true},
        %{"agent_name" => "browser-agent"}
      )

    assert req.flagged_external
  end

  test "PIN verify rejects wrong pin after set", %{user: u} do
    assert :ok = ApprovalPin.verify(u.id, "4242")
    assert {:error, :pin_invalid} = ApprovalPin.verify(u.id, "0000")
  end

  test "plain delivery for bookmark after approval", %{user: u} do
    {:ok, bm} =
      EAnyPanel.Panel.create_bookmark(%{"title" => "Ex", "url" => "https://example.com/x"})

    {:ok, req} =
      VaultRequests.create(
        u.id,
        %{
          "item" => "example.com",
          "item_kind" => "bookmark",
          "purpose" => "open link",
          "scope" => "use"
        },
        %{"agent_name" => "claude"}
      )

    assert req.delivery_mode == "plain"

    assert {:ok, approved} =
             VaultRequests.approve(u.id, req.id, "5555", :once, %{"device_confirmed" => true})

    item = approved[:item] || approved["item"]
    assert item.url =~ "example.com"
    assert bm.id == item.id
  end

  test "multi-approver quorum + message card without secret", %{user: u, pw: _pw} do
    peer =
      Accounts.create_user!(%{
        email: "peer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    assert {:ok, req} =
             VaultRequests.create(
               u.id,
               %{
                 "item" => "Mail",
                 "purpose" => "shared approve",
                 "scope" => "use",
                 "approver_ids" => [peer.id],
                 "required_approvals" => 2,
                 "source_system" => "erp",
                 "source_ref" => "sap-po-42"
               },
               %{"agent_name" => "sap-bot"}
             )

    assert req.required_approvals == 2
    assert req.source_system == "erp"
    assert is_integer(req.conversation_id)
    refute inspect(req) =~ "S3cret-VALUE"

    messages =
      EAnyPanel.Messaging.list_messages(u.id, req.conversation_id)

    assert Enum.any?(messages, fn m ->
             m.attachment_type == "vault_request" and m.attachment_id == req.id and
               not String.contains?(m.body || "", "S3cret")
           end)

    assert {:ok, partial} =
             VaultRequests.approve(u.id, req.id, "7777", :once, %{"device_confirmed" => true})

    assert partial.status == "pending"
    assert partial.approved_count == 1

    assert {:ok, final} =
             VaultRequests.approve(peer.id, req.id, "8888", :once, %{"device_confirmed" => true})

    assert final.status == "approved"
    refute inspect(final) =~ "S3cret-VALUE"
  end

  test "duplicate vote by the same user is rejected", %{user: u} do
    peer =
      Accounts.create_user!(%{
        email: "dup#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    {:ok, req} =
      VaultRequests.create(
        u.id,
        %{
          "item" => "Mail",
          "purpose" => "dup vote",
          "scope" => "use",
          "approver_ids" => [peer.id],
          "required_approvals" => 2
        },
        %{"agent_name" => "grok"}
      )

    assert {:ok, partial} =
             VaultRequests.approve(u.id, req.id, "1212", :once, %{"device_confirmed" => true})

    assert partial.status == "pending"
    assert partial.approved_count == 1

    assert {:error, :already_decided} =
             VaultRequests.approve(u.id, req.id, "1212", :once, %{"device_confirmed" => true})

    {:ok, still} = VaultRequests.get(u.id, req.id)
    assert still.status == "pending"
    assert VaultRequests.public(still).approved_count == 1
  end

  test "any rejection ends the request", %{user: u} do
    peer =
      Accounts.create_user!(%{
        email: "deny#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    {:ok, req} =
      VaultRequests.create(
        u.id,
        %{
          "item" => "Mail",
          "purpose" => "reject path",
          "scope" => "use",
          "approver_ids" => [peer.id],
          "required_approvals" => 2
        },
        %{"agent_name" => "claude"}
      )

    assert {:ok, denied} = VaultRequests.deny(peer.id, req.id, "3434")
    assert denied.status == "denied"

    assert {:error, {:not_pending, "denied"}} =
             VaultRequests.approve(u.id, req.id, "3434", :once, %{"device_confirmed" => true})
  end

  test "required_approvals cannot exceed eligible approvers", %{user: u} do
    assert {:error, :required_exceeds_approvers} =
             VaultRequests.create(
               u.id,
               %{
                 "item" => "Mail",
                 "purpose" => "impossible quorum",
                 "required_approvals" => 2
               },
               %{"agent_name" => "mcp"}
             )
  end

  test "default required_approvals stays 1 for existing clients", %{user: u} do
    {:ok, req} =
      VaultRequests.create(u.id, %{"item" => "Mail", "purpose" => "legacy", "scope" => "use"}, %{
        "agent_name" => "legacy"
      })

    assert req.required_approvals == 1
    assert is_integer(req.conversation_id)

    assert {:ok, approved} =
             VaultRequests.approve(u.id, req.id, "5656", :once, %{"device_confirmed" => true})

    assert approved.status == "approved"
  end

  test "generic approval item_kind needs no password item", %{user: u} do
    assert {:ok, req} =
             VaultRequests.create(
               u.id,
               %{
                 "item_kind" => "approval",
                 "title" => "PO onayı",
                 "purpose" => "SAP satınalma",
                 "scope" => "approve",
                 "source_system" => "sap"
               },
               %{"agent_name" => "erp"}
             )

    assert req.item_kind == "approval"
    assert req.delivery_mode == "none"

    assert {:ok, approved} =
             VaultRequests.approve(u.id, req.id, "3333", :once, %{"device_confirmed" => true})

    assert approved.status == "approved"
    assert (approved[:delivery] || approved["delivery"]) == "none"
  end
end
