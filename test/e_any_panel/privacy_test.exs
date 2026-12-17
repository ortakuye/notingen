defmodule EAnyPanel.PrivacyTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.{Accounts, Hub, PersonalPassword, Privacy, Sharing}

  setup do
    owner =
      Accounts.create_user!(%{
        email: "owner#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    other =
      Accounts.create_user!(%{
        email: "other#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, note} =
      Hub.save(owner.id, nil, %{"kind" => "note", "title" => "Gizli", "body" => "secret-body"})

    %{owner: owner, other: other, note: note}
  end

  test "new notes are private and invisible to others", %{owner: owner, other: other, note: note} do
    assert note.visibility == "private"
    assert Privacy.can_read?(owner, note)
    refute Privacy.can_read?(other, note)
    refute Privacy.can_read?(nil, note)
    assert {:error, :not_found} = Hub.get_for_reader(other, note.id)
    assert {:ok, _} = Hub.get_for_reader(owner, note.id)
  end

  test "sharing requires confirm and unshare revokes immediately", %{
    owner: owner,
    other: other,
    note: note
  } do
    assert_raise ArgumentError, fn ->
      Sharing.share_note!(owner, note.id, "public", false)
    end

    {:ok, shared} = Sharing.share_note!(owner, note.id, "public", true)
    assert shared.visibility == "public"
    assert is_binary(shared.public_slug)
    assert {:ok, _} = Sharing.get_public_note(shared.public_slug)
    assert Privacy.can_read?(other, shared)
    assert Privacy.can_read?(nil, shared)

    {:ok, private_again} = Sharing.unshare_note!(owner, note.id)
    assert private_again.visibility == "private"
    assert private_again.public_slug == nil
    assert {:error, :not_found} = Sharing.get_public_note(shared.public_slug)
    refute Privacy.can_read?(other, private_again)
  end

  test "passwords can never be shared", %{owner: owner} do
    password = %PersonalPassword{user_id: owner.id, title: "x", password: "y"}
    assert Privacy.never_shareable?(password)
    assert Privacy.authorize_share!(owner, password) == {:error, :forbidden_password}
    assert Sharing.share_password(owner, password) == {:error, :forbidden_password}
  end

  test "save cannot silently publish an existing private note", %{owner: owner, note: note} do
    {:ok, updated} =
      Hub.save(owner.id, note.id, %{
        "title" => "Hâlâ gizli",
        "body" => "x",
        "visibility" => "public",
        "public_slug" => "leak"
      })

    assert updated.visibility == "private"
    assert updated.public_slug in [nil, ""]
  end

  test "followers visibility requires an actual follow", %{owner: owner, other: other, note: note} do
    {:ok, shared} = Sharing.share_note!(owner, note.id, "followers", true)
    refute Privacy.can_read?(other, shared)
    refute Privacy.can_read?(nil, shared)

    {:ok, _} = EAnyPanel.Social.follow!(other.id, owner.id)
    assert Privacy.can_read?(other, shared)
  end
end
