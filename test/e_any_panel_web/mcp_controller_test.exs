defmodule EAnyPanelWeb.MCPControllerTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens, Cards}

  setup do
    user =
      Accounts.create_user!(%{
        email: "mcpc#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _token, raw} =
      ApiTokens.create(user.id, %{"name" => "t", "scopes" => "vault,cards,write"})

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
    assert body["result"]["required_approvals"] == 1
    refute inspect(body) =~ "nope"
  end

  test "MCP vault_request accepts required_approvals without leaking secrets", %{
    conn: conn,
    raw: raw,
    user: user
  } do
    peer =
      Accounts.create_user!(%{
        email: "mcppeer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    {:ok, _} =
      EAnyPanel.PersonalPasswords.create(user.id, %{
        "title" => "Mail",
        "password" => "MCP-SECRET-VALUE",
        "username" => "a@b.c"
      })

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "method" => "vault_request",
        "params" => %{
          "item" => "Mail",
          "purpose" => "n of m",
          "scope" => "use",
          "required_approvals" => 2,
          "approver_ids" => [peer.id],
          "source_system" => "ai"
        }
      })

    body = json_response(conn, 200)
    assert body["result"]["status"] == "pending"
    assert body["result"]["required_approvals"] == 2
    assert is_integer(body["result"]["conversation_id"])
    refute inspect(body) =~ "MCP-SECRET-VALUE"

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> get("/mcp/tools")

    tools = json_response(conn, 200)["tools"]
    vault = Enum.find(tools, &(&1["name"] == "vault_request"))
    assert vault["inputSchema"]["properties"]["required_approvals"]["type"] == "integer"
  end

  test "domain MCP tools stay owner scoped and secret free", %{conn: conn, raw: raw, user: user} do
    {:ok, password} =
      EAnyPanel.PersonalPasswords.create(user.id, %{
        "title" => "Panel",
        "username" => "demo",
        "password" => "mcp-secret-value"
      })

    {:ok, domain} =
      EAnyPanel.Domains.create(user.id, %{
        "name" => "mcp-card.test",
        "personal_password_id" => password.id,
        "registrar" => "ExampleReg"
      })

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 9,
        "method" => "domain_get",
        "params" => %{"id" => domain.id}
      })

    body = json_response(conn, 200)
    assert body["result"]["name"] == "mcp-card.test"
    assert body["result"]["password_linked"] == true
    refute inspect(body) =~ "mcp-secret-value"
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

  test "Streamable HTTP handshake: initialize, 202 notification, GET 405, tools/list", %{
    conn: conn,
    raw: raw
  } do
    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> put_req_header("accept", "application/json, text/event-stream")
      |> put_req_header("content-type", "application/json")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "initialize",
        "params" => %{
          "protocolVersion" => "2025-11-25",
          "capabilities" => %{},
          "clientInfo" => %{"name" => "chatgpt", "version" => "1"}
        }
      })

    assert %{
             "result" => %{
               "protocolVersion" => "2025-11-25",
               "serverInfo" => %{"name" => "notingen"},
               "capabilities" => %{"tools" => _}
             }
           } = json_response(conn, 200)

    assert get_resp_header(conn, "mcp-protocol-version") == ["2025-11-25"]

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> put_req_header("accept", "application/json, text/event-stream")
      |> put_req_header("mcp-protocol-version", "2025-11-25")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "method" => "notifications/initialized"
      })

    assert response(conn, 202) == ""

    conn =
      build_conn()
      |> put_req_header("accept", "text/event-stream")
      |> get("/mcp")

    assert response(conn, 405) == ""
    assert "POST" in get_resp_header(conn, "allow")

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> put_req_header("accept", "application/json, text/event-stream")
      |> put_req_header("mcp-protocol-version", "2025-11-25")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 2,
        "method" => "tools/list",
        "params" => %{}
      })

    assert %{"result" => %{"tools" => tools}} = json_response(conn, 200)
    names = Enum.map(tools, & &1["name"])
    assert "card_search" in names
    assert "note_save" in names
    assert "vault_request" in names
  end

  test "tools/call card_search works for authorized token", %{conn: conn, raw: raw, user: user} do
    assert {:ok, _card} =
             Cards.create(user.id, %{"title" => "VPN ACME", "body" => "portal"}, %{
               "actor" => "test"
             })

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> put_req_header("accept", "application/json, text/event-stream")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 3,
        "method" => "tools/call",
        "params" => %{
          "name" => "card_search",
          "arguments" => %{"query" => "ACME"}
        }
      })

    body = json_response(conn, 200)
    assert body["result"]["isError"] == false
    assert hd(body["result"]["content"])["type"] == "text"
    assert is_map(body["result"]["structuredContent"])
    assert is_list(body["result"]["structuredContent"]["items"])
    assert inspect(body["result"]["structuredContent"]["items"]) =~ "VPN ACME"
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

  test "unauthorized without bearer", %{conn: conn} do
    conn =
      conn
      |> put_req_header("accept", "application/json, text/event-stream")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "initialize",
        "params" => %{
          "protocolVersion" => "2025-03-26",
          "capabilities" => %{},
          "clientInfo" => %{}
        }
      })

    assert json_response(conn, 401)["error"] == "unauthorized"
    assert get_resp_header(conn, "www-authenticate") == ["Bearer"]
  end

  test "scope denial", %{conn: conn, user: user} do
    {:ok, _, raw} = ApiTokens.create(user.id, %{"name" => "limited", "scopes" => ["memory"]})

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{"method" => "card_create", "params" => %{"title" => "X"}})

    assert json_response(conn, 400)["error"]["message"] =~ "scope"
  end

  test "write scope allows task_create and task_complete", %{conn: conn, raw: raw} do
    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 10,
        "method" => "tools/call",
        "params" => %{
          "name" => "task_create",
          "arguments" => %{"text" => "MCP görev"}
        }
      })

    body = json_response(conn, 200)
    assert body["result"]["isError"] == false
    id = body["result"]["structuredContent"]["id"]
    assert is_integer(id)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 11,
        "method" => "tools/call",
        "params" => %{
          "name" => "task_complete",
          "arguments" => %{"id" => id}
        }
      })

    done = json_response(conn, 200)
    assert done["result"]["structuredContent"]["checked"] == true

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 12,
        "method" => "tools/call",
        "params" => %{
          "name" => "task_complete",
          "arguments" => %{"id" => id}
        }
      })

    again = json_response(conn, 200)
    assert again["result"]["structuredContent"]["checked"] == true
  end

  test "reminder_create writes a single reminder via task dual-write", %{
    conn: conn,
    raw: raw,
    user: user
  } do
    due =
      DateTime.utc_now()
      |> DateTime.add(7200, :second)
      |> DateTime.truncate(:second)
      |> DateTime.to_iso8601()

    before = length(EAnyPanel.Reminders.list_open(user.id))

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 13,
        "method" => "tools/call",
        "params" => %{
          "name" => "reminder_create",
          "arguments" => %{"title" => "Tek hatırlatıcı", "due_at" => due}
        }
      })

    body = json_response(conn, 200)
    assert body["result"]["isError"] == false
    assert is_integer(body["result"]["structuredContent"]["block_id"])
    assert length(EAnyPanel.Reminders.list_open(user.id)) == before + 1
  end

  test "card_search finds link bookmarks as well as notes", %{conn: conn, raw: raw, user: user} do
    assert {:ok, _} =
             EAnyPanel.Hub.save(user.id, nil, %{
               "kind" => "link",
               "title" => "Köksan VPN portal",
               "url" => "https://vpn.example/koksan",
               "tags" => "vpn"
             })

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 14,
        "method" => "tools/call",
        "params" => %{
          "name" => "card_search",
          "arguments" => %{"query" => "VPN"}
        }
      })

    body = json_response(conn, 200)
    assert inspect(body["result"]["structuredContent"]["items"]) =~ "Köksan VPN"
  end

  test "card_search finds Bağlantılar content link blocks by title", %{
    conn: conn,
    raw: raw,
    user: user
  } do
    assert {:ok, _} =
             EAnyPanel.Content.add_link_block(user.id, %{
               "title" => "Gratis VPN gateway",
               "url" => "https://vpn.example/gratis",
               "tags" => "vpn"
             })

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 15,
        "method" => "tools/call",
        "params" => %{
          "name" => "card_search",
          "arguments" => %{"query" => "Gratis VPN"}
        }
      })

    body = json_response(conn, 200)
    items = body["result"]["structuredContent"]["items"]
    assert is_list(items)

    assert Enum.any?(items, fn item ->
             item["title"] =~ "Bağlantılar" or item["title"] =~ "Gratis"
           end)
  end

  test "hub_note_create stores hashtags and hub_note_search finds them", %{
    conn: conn,
    raw: raw
  } do
    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 21,
        "method" => "tools/call",
        "params" => %{
          "name" => "hub_note_create",
          "arguments" => %{
            "title" => "Fikir",
            "body" => "Ilk taslak #Fikri",
            "tags" => ""
          }
        }
      })

    body = json_response(conn, 200)
    assert body["result"]["isError"] == false
    note = body["result"]["structuredContent"]
    assert note["title"] == "Fikir"
    assert note["tags"] =~ "Fikri"
    id = note["id"]

    search =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 22,
        "method" => "tools/call",
        "params" => %{
          "name" => "hub_note_search",
          "arguments" => %{"query" => "Fikri"}
        }
      })
      |> json_response(200)

    items = search["result"]["structuredContent"]["items"]
    assert Enum.any?(items, &(&1["id"] == id))

    tags =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 23,
        "method" => "tools/call",
        "params" => %{"name" => "hashtag_list", "arguments" => %{}}
      })
      |> json_response(200)

    assert "Fikri" in tags["result"]["structuredContent"]["items"]
  end
end
