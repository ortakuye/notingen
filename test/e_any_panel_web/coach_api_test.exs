defmodule EAnyPanelWeb.CoachApiTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens, Capabilities}

  setup do
    user =
      Accounts.create_user!(%{
        email: "coachapi#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    {:ok, _token, raw} = ApiTokens.create(user.id, %{name: "cli", scopes: "cards,write"})
    %{user: user, token: raw}
  end

  test "REST coach roster, members, homework, progress and role", %{conn: conn, token: token} do
    roster =
      auth(conn, token)
      |> get("/api/coach/roster?activity_slug=futbol")
      |> json_response(200)

    assert roster["roster"]["activity_slug"] == "futbol"
    assert roster["roster"]["role"] == "antrenor"
    code = roster["roster"]["invite_code"]

    created =
      auth(build_conn(), token)
      |> json_post("/api/coach/members", %{name: "Ali", jersey_no: "10", role: "oyuncu"})
      |> json_response(201)

    assert created["member"]["name"] == "Ali"
    assert created["member"]["role"] == "oyuncu"

    pasted =
      auth(build_conn(), token)
      |> json_post("/api/coach/members", %{paste: "Efe #7\nKerem #4"})
      |> json_response(201)

    assert pasted["added"] == 2

    yoga =
      auth(build_conn(), token)
      |> json_post("/api/coach/members?activity_slug=yoga", %{name: "Deniz", role: "oyuncu"})
      |> json_response(201)

    assert yoga["member"]["name"] == "Deniz"

    batch =
      auth(build_conn(), token)
      |> json_post("/api/coach/assignments", %{
        title: "Sol ayak duvar pası",
        all: true,
        save_note: true
      })
      |> json_response(201)

    assignment_id = hd(batch["batch"]["members"])["id"]

    updated =
      auth(build_conn(), token)
      |> json_patch("/api/coach/assignments/#{assignment_id}", %{
        status: "done",
        feedback: "Güzel"
      })
      |> json_response(200)

    assert updated["assignment"]["status"] == "done"

    progress =
      auth(build_conn(), token)
      |> get("/api/coach/progress")
      |> json_response(200)

    assert progress["done_count"] == 1
    assert progress["roster"]["invite_code"] == code
  end

  test "MCP coach tools list members and give homework", %{token: token} do
    add =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "tools/call",
        "params" => %{
          "name" => "coach_member_add",
          "arguments" => %{"name" => "Ali", "jersey_no" => "10", "role" => "oyuncu"}
        }
      })
      |> json_response(200)

    assert add["result"]["isError"] == false

    give =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 2,
        "method" => "tools/call",
        "params" => %{
          "name" => "coach_assignment_give",
          "arguments" => %{"title" => "Duvar pası", "all" => true}
        }
      })
      |> json_response(200)

    assert give["result"]["isError"] == false
    batch = give["result"]["structuredContent"]
    assignment_id = hd(batch["members"])["id"]

    status =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 3,
        "method" => "tools/call",
        "params" => %{
          "name" => "coach_assignment_status",
          "arguments" => %{"id" => assignment_id, "status" => "struggled"}
        }
      })
      |> json_response(200)

    assert status["result"]["structuredContent"]["status"] == "struggled"

    progress =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 4,
        "method" => "tools/call",
        "params" => %{"name" => "coach_progress", "arguments" => %{}}
      })
      |> json_response(200)

    assert progress["result"]["structuredContent"]["member_count"] >= 1
  end

  defp auth(conn, token), do: put_req_header(conn, "authorization", "Bearer " <> token)

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end

  defp json_patch(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> patch(path, Jason.encode!(body))
  end
end
