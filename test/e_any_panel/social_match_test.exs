defmodule EAnyPanel.SocialMatchTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Content, Hub, Matchmaking, Messaging, Sharing, Social}

  defp user!(prefix) do
    Accounts.create_user!(%{
      email: "#{prefix}#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "shared note appears in feed; unshare removes it" do
    a = user!("sa")
    b = user!("sb")
    Social.follow!(b.id, a.id)

    {:ok, note} =
      Hub.save(a.id, nil, %{
        "kind" => "note",
        "title" => "Paylaş",
        "body" => "merhaba",
        "status" => "open"
      })

    {:ok, note} = Sharing.share_note!(a, note.id, "public", true)
    {:ok, post} = Social.publish_from_note!(a, note.id)
    assert Enum.any?(Social.feed_for(b.id), &(&1.id == post.id))

    {:ok, _} = Sharing.unshare_note!(a, note.id)
    Social.revoke_for_note!(a, note.id)
    refute Enum.any?(Social.feed_for(b.id), &(&1.id == post.id))
  end

  test "mutual match accept opens conversation" do
    a = user!("ma")
    b = user!("mb")

    {:ok, _} =
      Matchmaking.update_profile(a.id, %{
        "headline" => "SAP",
        "offers" => "entegrasyon",
        "seeks" => "ürün",
        "discoverable" => true
      })

    {:ok, _} =
      Matchmaking.update_profile(b.id, %{
        "headline" => "Ürün",
        "offers" => "ürün",
        "seeks" => "entegrasyon",
        "discoverable" => true
      })

    assert Enum.any?(Matchmaking.suggestions(a.id), &(&1.user_id == b.id))
    {:ok, _} = Matchmaking.express_interest(a.id, b.id, "Ortak: ürün")
    {:ok, _intent, conv} = Matchmaking.accept(b.id, a.id)
    assert conv.id
    assert Enum.any?(Messaging.list_conversations(a.id), &(&1.id == conv.id))
  end

  test "closed profile gets no suggestions" do
    a = user!("ca")
    b = user!("cb")

    {:ok, _} =
      Matchmaking.update_profile(a.id, %{
        "headline" => "Kapalı",
        "offers" => "x",
        "seeks" => "ürün",
        "discoverable" => false
      })

    {:ok, _} =
      Matchmaking.update_profile(b.id, %{
        "headline" => "Açık",
        "offers" => "ürün",
        "seeks" => "x",
        "discoverable" => true
      })

    assert Matchmaking.suggestions(a.id) == []
  end

  test "password blocks stay unshareable" do
    u = user!("pw")
    {:ok, page} = Content.create_page(u.id, %{"title" => "Kasa"})

    {:ok, block} =
      Content.insert_block(u.id, page.id, %{
        "type" => "password",
        "attrs" => %{"title" => "Mail"}
      })

    assert EAnyPanel.Privacy.never_shareable?(block)
    assert {:error, :forbidden_password} = EAnyPanel.Privacy.authorize_share!(u, block)
  end
end
