defmodule EAnyPanel.HubMdMirrorSaveTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Content, Hub}
  alias EAnyPanel.Documents.Mirror
  alias EAnyPanel.Notes.MdMirror

  defp user! do
    Accounts.create_user!(%{
      email: "hubmd#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "successful save updates the markdown copy when mirror is on" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Ayna not",
        "body" => "ilk govde",
        "status" => "open"
      })

    {:ok, note} = MdMirror.set(user.id, note.id, true, "notlar")
    path = Mirror.safe_join!(user.id, MdMirror.relative_path(note))
    assert File.read!(path) =~ "ilk govde"

    {:ok, updated} =
      Hub.save(user.id, note.id, %{
        "kind" => "note",
        "title" => "Ayna not",
        "body" => "ilk govde\nikinci satir",
        "status" => "open",
        "expected_rev" => note.rev
      })

    assert updated.body == "ilk govde\nikinci satir"
    assert File.read!(path) =~ "ikinci satir"
  end

  test "stale conflicting save does not rewrite the markdown copy" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Cakisma",
        "body" => "sunucu",
        "status" => "open"
      })

    {:ok, note} = MdMirror.set(user.id, note.id, true, "notlar")

    {:ok, current} =
      Hub.save(user.id, note.id, %{
        "kind" => "note",
        "body" => "sunucu guncel",
        "expected_rev" => note.rev
      })

    path = Mirror.safe_join!(user.id, MdMirror.relative_path(current))
    assert File.read!(path) =~ "sunucu guncel"

    assert {:error, {:conflict, conflicted}} =
             Hub.save(user.id, note.id, %{
               "kind" => "note",
               "body" => "eski cihaz kopyasi",
               "expected_rev" => note.rev
             })

    assert conflicted.body == "sunucu guncel"
    body = File.read!(path)
    assert body =~ "sunucu guncel"
    refute body =~ "eski cihaz kopyasi"
    assert Hub.get(user.id, note.id).body == "sunucu guncel"
  end

  test "markdown write failure does not lose or block the note save" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Disk yok",
        "body" => "kayit durur",
        "status" => "open"
      })

    {:ok, note} = MdMirror.set(user.id, note.id, true, "notlar")

    original = Application.get_env(:e_any_panel, EAnyPanel.Documents, [])

    blocked =
      Path.join(System.tmp_dir!(), "notingen-md-block-#{System.unique_integer([:positive])}")

    File.write!(blocked, "not-a-directory")

    try do
      Application.put_env(:e_any_panel, EAnyPanel.Documents, root: blocked)

      assert {:ok, updated} =
               Hub.save(user.id, note.id, %{
                 "kind" => "note",
                 "body" => "kayit durur ve disk hatasi yutulur",
                 "expected_rev" => note.rev
               })

      assert updated.body == "kayit durur ve disk hatasi yutulur"
      assert Hub.get(user.id, note.id).body == "kayit durur ve disk hatasi yutulur"
    after
      Application.put_env(:e_any_panel, EAnyPanel.Documents, original)
      File.rm(blocked)
    end
  end

  test "password block secrets never land in the markdown copy" do
    user = user!()
    {:ok, page} = Content.create_page(user.id, %{"title" => "Kasa notu"})

    {:ok, _} =
      Content.insert_block(user.id, page.id, %{
        "type" => "password",
        "attrs" => %{"title" => "Kasa", "secret" => "gizli-md-yazilmamali"}
      })

    {:ok, note} = MdMirror.set(user.id, page.id, true, "ajanlar")
    path = Mirror.safe_join!(user.id, MdMirror.relative_path(note))
    body = File.read!(path)
    refute body =~ "gizli-md-yazilmamali"

    {:ok, _} =
      Hub.save(user.id, page.id, %{
        "kind" => "note",
        "body" => "yalniz baslik guncellemesi degil govde",
        "expected_rev" => Hub.get(user.id, page.id).rev
      })

    refute File.read!(path) =~ "gizli-md-yazilmamali"
  end
end
