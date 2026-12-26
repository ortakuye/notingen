defmodule EAnyPanelWeb.ActivitySubmissionApiTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens, Capabilities, SkillPath}

  setup do
    user =
      Accounts.create_user!(%{
        email: "subapi#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    {:ok, _} = SkillPath.ensure_profile(user.id)
    {:ok, _token, raw} = ApiTokens.create(user.id, %{name: "agent", scopes: "cards,write"})
    %{user: user, token: raw}
  end

  test "lists pending submissions and accepts AI review with role", %{
    conn: conn,
    token: token,
    user: user
  } do
    {:ok, attempt} =
      SkillPath.submit_attempt(user.id, "trivela", %{
        "youtube_url" => "https://www.youtube.com/shorts/0jrcJv1xhvE"
      })

    listed =
      conn
      |> auth(token)
      |> get("/api/activity/submissions?activity=futbol&status=open")
      |> json_response(200)

    assert Enum.any?(listed["submissions"], &(&1["id"] == attempt.id))
    assert hd(listed["submissions"])["activity_slug"] == "futbol"

    requested =
      auth(build_conn(), token)
      |> post("/api/activity/submissions/#{attempt.id}/request_ai")
      |> json_response(200)

    assert requested["submission"]["status"] == "ai_requested"

    reviewed =
      auth(build_conn(), token)
      |> post("/api/activity/submissions/#{attempt.id}/review", %{
        decision: "approved",
        stars: 3,
        feedback: "Hareket tamam",
        reviewer_role: "ai",
        reviewer_name: "TestBot"
      })
      |> json_response(200)

    assert reviewed["submission"]["status"] == "approved"
    assert reviewed["submission"]["reviewer_role"] == "ai"
    assert reviewed["submission"]["approval_badge"] == "AI Onaylı"
  end

  test "MCP lists and reviews activity submissions", %{conn: conn, token: token, user: user} do
    {:ok, attempt} =
      SkillPath.submit_attempt(user.id, "trivela", %{
        "youtube_url" => "https://youtu.be/0jrcJv1xhvE"
      })

    listed =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "activity_submission_list",
        "params" => %{"activity_slug" => "futbol", "status" => "pending"}
      })
      |> json_response(200)

    assert Enum.any?(listed["result"]["submissions"], &(&1["id"] == attempt.id))

    reviewed =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 2,
        "method" => "tools/call",
        "params" => %{
          "name" => "activity_submission_review",
          "arguments" => %{
            "id" => attempt.id,
            "decision" => "approved",
            "stars" => 2,
            "feedback" => "Tamam",
            "reviewer_role" => "antrenor",
            "reviewer_name" => "Koc"
          }
        }
      })
      |> json_response(200)

    payload = reviewed["result"]["structuredContent"]
    assert payload["reviewer_role"] == "antrenor"
    assert payload["approval_badge"] == "Antrenör Onaylı"
  end

  defp auth(conn, token) do
    conn
    |> put_req_header("authorization", "Bearer #{token}")
    |> put_req_header("content-type", "application/json")
  end
end
