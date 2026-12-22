defmodule EAnyPanel.MdMirrorTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Content, Hub, Infra}
  alias EAnyPanel.Documents.Mirror
  alias EAnyPanel.Notes.MdMirror

  defp user! do
    Accounts.create_user!(%{
      email: "md#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "default note save does not write a markdown file" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Sadece DB",
        "body" => "govde",
        "status" => "open"
      })

    refute note.md_mirror
    path = Mirror.safe_join!(user.id, MdMirror.relative_path(note))
    refute File.exists?(path)
  end

  test "opt-in writes server markdown and DOX AGENTS.md without password secrets" do
    user = user!()
    {:ok, page} = Content.create_page(user.id, %{"title" => "Ajan brifi"})

    {:ok, _} =
      Hub.save(user.id, page.id, %{
        "kind" => "note",
        "title" => "Ajan brifi",
        "body" => "Once AGENTS.md oku",
        "status" => "open"
      })

    {:ok, _} =
      Content.insert_block(user.id, page.id, %{
        "type" => "password",
        "attrs" => %{"title" => "Kasa", "secret" => "gizli-deger-yazilmamali"}
      })

    {:ok, note} = MdMirror.set(user.id, page.id, true, "ajanlar")
    assert note.md_mirror
    assert note.md_folder == "ajanlar"

    note_path = Mirror.safe_join!(user.id, MdMirror.relative_path(note))
    agents_root = Mirror.safe_join!(user.id, "notlar/AGENTS.md")
    agents_child = Mirror.safe_join!(user.id, "notlar/ajanlar/AGENTS.md")

    assert File.exists?(note_path)
    assert File.exists?(agents_root)
    assert File.exists?(agents_child)

    body = File.read!(note_path)
    assert body =~ "Ajan brifi"
    refute body =~ "gizli-deger-yazilmamali"

    agents = File.read!(agents_child)
    assert agents =~ "## Purpose"
    assert agents =~ "## Ownership"
    assert agents =~ "## Local Contracts"
    assert agents =~ "## Work Guidance"
    assert agents =~ "## Verification"
    assert agents =~ "## Child DOX Index"
    assert agents =~ "AGENTS.md` günlük değildir"
  end

  test "turning mirror off removes the note file" do
    user = user!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Gecici",
        "body" => "silinecek kopya",
        "status" => "open"
      })

    {:ok, note} = MdMirror.set(user.id, note.id, true, "notlar")
    path = Mirror.safe_join!(user.id, MdMirror.relative_path(note))
    assert File.exists?(path)

    {:ok, note} = MdMirror.set(user.id, note.id, false, "notlar")
    refute note.md_mirror
    refute File.exists?(path)
  end

  test "server connection note writes SSH hint and omits password material" do
    user = user!()
    _ = Infra.ensure_defaults!(user.id)
    [host | _] = Infra.list_hosts(user.id)

    {:ok, _} =
      Infra.update_host(user.id, host.id, %{
        "ssh_host" => "203.0.113.10",
        "ssh_user" => "ubuntu",
        "ssh_port" => 22,
        "notes" => "Panel bu makinede"
      })

    {:ok, note} = MdMirror.save_host_note(user.id, host.id)
    assert note.md_folder == "sunucular"
    assert note.md_mirror

    body = File.read!(Mirror.safe_join!(user.id, MdMirror.relative_path(note)))
    assert body =~ "ssh"
    assert body =~ "203.0.113.10"
    assert body =~ "## Local Contracts"
    refute body =~ "BEGIN OPENSSH"
    refute String.downcase(body) =~ "password:"
  end
end
