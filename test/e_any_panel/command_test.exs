defmodule EAnyPanel.CommandTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Command, Hub, Messaging}

  defp user(attrs \\ %{}) do
    Accounts.create_user!(
      Map.merge(
        %{
          email: "cmd#{System.unique_integer([:positive])}@test.local",
          password: "Testing123!",
          role: "admin"
        },
        attrs
      )
    )
  end

  test "empty query returns t-codes and #/@ hints" do
    admin = user()
    items = Command.suggest(admin.id, "")

    assert Enum.any?(items, &(&1.kind == "tcode" and &1.label == "NOT"))
    assert Enum.any?(items, &(&1.kind == "hint" and &1.label == "#tag"))
    assert Enum.any?(items, &(&1.kind == "hint" and &1.label == "@user"))
  end

  test "t-code and nav matching open known destinations" do
    admin = user()
    items = Command.suggest(admin.id, "gel")

    assert Enum.any?(items, fn i ->
             i.kind == "nav" and i.href == "/admin/notingen/gelen"
           end)
  end

  test "#tag filters to existing tags and can create tagged notes" do
    admin = user()

    {:ok, _} =
      Hub.save(admin.id, nil, %{
        "kind" => "note",
        "title" => "Work plan",
        "body" => "x",
        "tags" => "work,sprint",
        "status" => "open"
      })

    items = Command.suggest(admin.id, "#wor")
    assert Enum.any?(items, &(&1.kind == "tag" and &1.label == "#work"))
    assert Enum.any?(items, &(&1.href == "/admin/notingen?tag=work"))

    create = Command.suggest(admin.id, "#brandnew")
    assert [%{run: "note", payload: %{"tags" => "brandnew"}} | _] = create
  end

  test "@username suggests peers and run opens a direct conversation" do
    admin = user(%{username: "alice#{System.unique_integer([:positive])}"})
    peer = user(%{username: "bob#{System.unique_integer([:positive])}"})

    items = Command.suggest(admin.id, "@#{peer.username}")
    assert Enum.any?(items, &(&1.kind == "mention" and &1.run == "message"))

    assert {:ok, %{navigate: path}} =
             Command.run(admin.id, "message", %{"peer_id" => peer.id})

    assert path =~ ~r|/admin/messages/\d+|
    assert {:ok, _} = Messaging.ensure_direct(admin.id, peer.id)
  end

  test "not TITLE creates a note via run" do
    admin = user()
    items = Command.suggest(admin.id, "not Market list")
    assert Enum.any?(items, &(&1.run == "note"))

    assert {:ok, %{navigate: path, flash: _}} =
             Command.run(admin.id, "note", %{
               "title" => "Market list",
               "body" => "",
               "tags" => ""
             })

    assert path =~ ~r|/admin/notingen/n/\d+|
    assert [%{title: "Market list"}] = Hub.list(admin.id, "note", "Market", "")
  end

  test "https URL suggests save-link action" do
    admin = user()
    url = "https://example.com/page"
    items = Command.suggest(admin.id, url)
    assert Enum.any?(items, &(&1.run == "link" and &1.payload["url"] == url))

    assert {:ok, %{navigate: "/admin/notingen?view=links"}} =
             Command.run(admin.id, "link", %{"url" => url, "title" => url})
  end
end
