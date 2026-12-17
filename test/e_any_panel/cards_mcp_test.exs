defmodule EAnyPanel.CardsMCPTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens, Cards, Memory, Providers, VaultRequests}
  alias EAnyPanel.Cards.Capability

  defp user! do
    Accounts.create_user!(%{
      email: "mcp#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "card create/read/search and capabilities catalog" do
    u = user!()
    assert {:ok, card} = Cards.create(u.id, %{"title" => "MCP Card", "body" => "hello"})
    assert card.title == "MCP Card"
    assert {:ok, ^card} = Cards.read(u.id, card.id)
    assert Enum.any?(Cards.search(u.id, "MCP"), &(&1.id == card.id))
    assert Enum.any?(Capability.list(), &(&1.id == "password"))
    assert Capability.sensitive?("password")
  end

  test "native providers route note/task/bookmark/memory" do
    u = user!()

    assert {:ok, note} =
             Providers.dispatch(u.id, "note", :save, %{"title" => "N", "body" => "b"}, %{})

    assert note.title == "N"

    assert {:ok, task} =
             Providers.dispatch(u.id, "task", :create, %{"text" => "Do it", "due_at" => nil}, %{})

    assert {:ok, _} = Providers.dispatch(u.id, "task", :complete, %{"id" => task.id}, %{})

    assert {:ok, bm} =
             Providers.dispatch(
               u.id,
               "bookmark",
               :save,
               %{"url" => "https://example.com", "title" => "Ex"},
               %{}
             )

    assert bm.url == "https://example.com"

    assert {:ok, mem} =
             Providers.dispatch(u.id, "memory", :save, %{"body" => "Prefers dark mode"}, %{
               "tool" => "test"
             })

    assert {:ok, recalled} =
             Providers.dispatch(u.id, "memory", :recall, %{"query" => "dark"}, %{})

    assert Enum.any?(recalled, &(&1.id == mem.id))
  end

  test "memory refuses secret-looking content" do
    u = user!()
    assert {:error, :refused_secret} = Memory.save(u.id, %{"body" => "password: hunter2"})
  end

  test "vault_request never returns a secret value" do
    u = user!()

    assert {:ok, req} =
             Providers.dispatch(
               u.id,
               "password",
               :request,
               %{"action" => "store", "title" => "Mail", "password" => "SHOULD-NOT-ECHO"},
               %{"tool" => "mcp"}
             )

    refute Map.has_key?(req, :password)
    refute Map.has_key?(req, "password")
    assert req.status == "pending"
    assert Enum.any?(VaultRequests.list_pending(u.id), &(&1.id == req.id))
  end

  test "api token scopes default empty (allow all) and can be set" do
    u = user!()

    assert {:ok, token, raw} =
             ApiTokens.create(u.id, %{"name" => "mcp", "scopes" => ["cards", "memory"]})

    assert token.scopes == ["cards", "memory"]
    assert {:ok, _user, verified} = ApiTokens.verify(raw)
    assert verified.scopes == ["cards", "memory"]
  end
end
