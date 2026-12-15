defmodule EAnyPanelWeb.MCPControllerTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens}

  setup do
    user =
      Accounts.create_user!(%{
        email: "mcpc#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _token, raw} = ApiTokens.create(user.id, %{"name" => "t", "scopes" => []})
    %{user: user, raw: raw}
  end

  test "POST /mcp card_create and vault_request", %{conn: conn, raw: raw} do
    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "card_create",
        "params" => %{"title" => "From MCP", "body" => "hi"}
      })

    assert %{"result" => %{"title" => "From MCP", "id" => id}} = json_response(conn, 200)
    assert is_integer(id)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "method" => "vault_request",
        "params" => %{"action" => "reveal", "title" => "Bank", "secret" => "nope"}
      })

    body = json_response(conn, 200)
    assert body["result"]["status"] == "pending"
    refute inspect(body) =~ "nope"
  end

  test "GET /mcp/tools lists tools", %{conn: conn, raw: raw} do
    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> get("/mcp/tools")

    assert %{"tools" => tools} = json_response(conn, 200)
    names = Enum.map(tools, & &1["name"])
    assert "card_create" in names
    assert "vault_request" in names
    assert "memory_recall" in names
    assert Enum.all?(tools, &Map.has_key?(&1, "inputSchema"))
  end

  test "ChatGPT-style initialize tools/list tools/call", %{conn: conn, raw: raw} do
    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "initialize",
        "params" => %{
          "protocolVersion" => "2024-11-05",
          "capabilities" => %{},
          "clientInfo" => %{"name" => "chatgpt", "version" => "1"}
        }
      })

    assert %{
             "result" => %{
               "protocolVersion" => "2024-11-05",
               "serverInfo" => %{"name" => "notingen"}
             }
           } = json_response(conn, 200)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 2,
        "method" => "tools/list",
        "params" => %{}
      })

    assert %{"result" => %{"tools" => tools}} = json_response(conn, 200)
    assert Enum.any?(tools, &(&1["name"] == "note_save"))

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 3,
        "method" => "tools/call",
        "params" => %{
          "name" => "card_create",
          "arguments" => %{"title" => "ChatGPT MCP", "body" => "ok"}
        }
      })

    body = json_response(conn, 200)
    assert body["result"]["isError"] == false
    assert hd(body["result"]["content"])["type"] == "text"
    assert body["result"]["structuredContent"]["title"] == "ChatGPT MCP"
  end

  test "scope denial", %{conn: conn, user: user} do
    {:ok, _, raw} = ApiTokens.create(user.id, %{"name" => "limited", "scopes" => ["memory"]})

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{"method" => "card_create", "params" => %{"title" => "X"}})

    assert json_response(conn, 400)["error"]["message"] =~ "scope"
  end
end
