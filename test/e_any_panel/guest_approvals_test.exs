defmodule EAnyPanel.GuestApprovalsTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, Content, GuestApprovals, Hub}

  defp user! do
    Accounts.create_user!(%{
      email: "gst#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  defp note!(user) do
    {:ok, note} =
      Hub.save(user.id, nil, %{
        kind: "note",
        title: "Sözleşme",
        body: "Merhaba",
        status: "open",
        minutes: 0
      })

    note
  end

  test "disabled module cannot share" do
    user = user!()
    note = note!(user)
    assert {:error, :capability_disabled} = GuestApprovals.create_share(user.id, note.id, %{})
  end

  test "guest sees allowed blocks and never password blocks" do
    user = user!()
    Capabilities.enable(user.id, "guest_approvals")
    note = note!(user)

    {:ok, para} =
      Content.insert_block(user.id, note.id, %{
        "type" => "paragraph",
        "attrs" => %{"text" => "Açık madde"}
      })

    {:ok, secret} =
      Content.insert_block(user.id, note.id, %{
        "type" => "password",
        "attrs" => %{"title" => "Kasa"}
      })

    {:ok, _share, token} =
      GuestApprovals.create_share(user.id, note.id, %{
        "allowed_block_ids" => [para.id, secret.id],
        "include_body" => true
      })

    {:ok, view} = GuestApprovals.fetch_public(token)
    assert Enum.map(view.blocks, & &1.id) == [para.id]
    refute Enum.any?(view.blocks, &(&1.type == "password"))
    refute inspect(view) =~ "password_plain"
  end

  test "PIN and wet signature record local proof without 5070 claim" do
    user = user!()
    Capabilities.enable(user.id, "guest_approvals")
    note = note!(user)

    {:ok, _share, token} =
      GuestApprovals.create_share(user.id, note.id, %{"signature_tier" => "wet"})

    assert {:ok, sig} =
             GuestApprovals.sign(token, %{
               "signer_name" => "Ayşe",
               "method" => "wet",
               "signature_svg" => "<svg></svg>"
             })

    assert sig.signer_name == "Ayşe"
    assert sig.legal_claim == "wet_capture"
    refute sig.legal_claim == "qualified_5070"
    assert is_binary(sig.payload_hash)
  end

  test "external esign upload stores hash metadata and is not labelled qualified" do
    user = user!()
    Capabilities.enable(user.id, "guest_approvals")
    note = note!(user)

    {:ok, _share, token} =
      GuestApprovals.create_share(user.id, note.id, %{"signature_tier" => "esign"})

    assert {:ok, sig} =
             GuestApprovals.sign(token, %{
               "signer_name" => "Mehmet",
               "method" => "esign",
               "file_base64" => Base.encode64("fake-p7s"),
               "filename" => "imza.p7s"
             })

    assert sig.legal_claim == "external_esignature"
    assert is_binary(sig.artifact_hash)
  end

  test "blank signer name stores a friendly guest name" do
    user = user!()
    Capabilities.enable(user.id, "guest_approvals")
    note = note!(user)

    {:ok, _share, token} =
      GuestApprovals.create_share(user.id, note.id, %{"signature_tier" => "pin"})

    assert {:ok, sig} = GuestApprovals.sign(token, %{"signer_name" => "", "method" => "pin"})
    refute sig.signer_name in [nil, ""]
    refute sig.signer_name =~ ~r/guest/i
    refute sig.signer_name =~ ~r/\d{3,}/
  end
end
