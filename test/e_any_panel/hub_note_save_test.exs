defmodule EAnyPanel.HubNoteSaveTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Hub}

  defp user! do
    Accounts.create_user!(%{
      email: "hubsave#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "safe get returns nil for missing or invalid ids" do
    user = user!()
    assert Hub.get(user.id, 9_999_999) == nil
    assert Hub.get(user.id, "abc") == nil
    assert Hub.get(user.id, nil) == nil
  end

  test "stale body revision is rejected instead of overwritten" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "SAP",
        "body" => "ilk",
        "status" => "open"
      })

    {:ok, updated} =
      Hub.save(user.id, note.id, %{
        "kind" => "note",
        "title" => "SAP",
        "body" => "ilk\nikinci",
        "status" => "open",
        "expected_rev" => note.rev
      })

    assert updated.body == "ilk\nikinci"
    assert updated.rev == note.rev + 1

    assert {:error, {:conflict, current}} =
             Hub.save(user.id, note.id, %{
               "kind" => "note",
               "title" => "SAP",
               "body" => "eski kopya",
               "status" => "open",
               "expected_rev" => note.rev
             })

    assert current.body == "ilk\nikinci"
    assert Hub.get(user.id, note.id).body == "ilk\nikinci"
  end

  test "title save without body does not clobber a newer body" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Eski",
        "body" => "ilk",
        "status" => "open"
      })

    {:ok, _} =
      Hub.save(user.id, note.id, %{
        "kind" => "note",
        "body" => "ilk\nikinci ek",
        "expected_rev" => note.rev
      })

    {:ok, titled} =
      Hub.save(user.id, note.id, %{
        "kind" => "note",
        "title" => "Yeni baslik"
      })

    assert titled.title == "Yeni baslik"
    assert titled.body == "ilk\nikinci ek"
  end

  test "revisions can restore an earlier body" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Rev",
        "body" => "bir",
        "status" => "open"
      })

    {:ok, second} =
      Hub.save(user.id, note.id, %{
        "body" => "iki",
        "expected_rev" => note.rev
      })

    {:ok, restored} = Hub.restore_revision(user.id, note.id, note.rev, second.rev)
    assert restored.body == "bir"
    assert restored.rev == second.rev + 1
  end
end
