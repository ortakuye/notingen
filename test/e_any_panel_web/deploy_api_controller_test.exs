defmodule EAnyPanelWeb.DeployApiControllerTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens, DeployGate}

  @sha "cccccccccccccccccccccccccccccccccccccccc"

  setup do
    admin =
      Accounts.create_user!(%{
        email: "deployapi#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _token, raw} = ApiTokens.create(admin.id, %{name: "Deploy bot"})
    {:ok, admin: admin, api_token: raw}
  end

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end

  defp bearer(conn, token) do
    put_req_header(conn, "authorization", "Bearer #{token}")
  end

  test "creates a pending request with the dedicated API token", %{conn: conn} do
    created =
      conn
      |> bearer("test-deploy-api-token")
      |> json_post("/api/deploy/requests", %{
        branch: "main",
        commit_sha: @sha,
        title: "API istek",
        summary: "bot",
        risk_level: "medium",
        has_migrations: true
      })
      |> json_response(201)

    assert created["request"]["status"] == "pending"
    assert created["request"]["commit_sha"] == @sha
    assert created["request"]["has_migrations"] == true
  end

  test "creates a pending request with an admin eany token", %{conn: conn, api_token: token} do
    created =
      conn
      |> bearer(token)
      |> json_post("/api/deploy/requests", %{
        branch: "main",
        commit_sha: @sha,
        title: "Kişisel token"
      })
      |> json_response(201)

    assert created["request"]["status"] == "pending"
  end

  test "API cannot approve or self-approve", %{conn: conn, api_token: token, admin: admin} do
    created =
      conn
      |> bearer(token)
      |> json_post("/api/deploy/requests", %{
        branch: "main",
        commit_sha: @sha,
        title: "Onay denemesi",
        status: "approved"
      })
      |> json_response(403)

    assert created["error"] == "human_approval_required"

    {:ok, request} =
      DeployGate.create_request(
        %{"branch" => "main", "commit_sha" => @sha, "title" => "Bekle"},
        "bot"
      )

    approve =
      build_conn()
      |> bearer(token)
      |> json_post("/api/deploy/requests/#{request.id}/approve", %{})
      |> json_response(403)

    assert approve["error"] == "human_approval_required"
    assert DeployGate.get(request.id).status == "pending"

    reject =
      build_conn()
      |> bearer("test-deploy-api-token")
      |> json_post("/api/deploy/requests/#{request.id}/reject", %{})
      |> json_response(403)

    assert reject["error"] == "human_approval_required"
    assert {:ok, _, _} = DeployGate.approve(request.id, admin)
  end

  test "claim requires deployer token, is single-use, and rejects SHA mismatch", %{
    conn: conn,
    admin: admin
  } do
    {:ok, request} =
      DeployGate.create_request(
        %{"branch" => "main", "commit_sha" => @sha, "title" => "Claim"},
        "bot"
      )

    {:ok, _, _} = DeployGate.approve(request.id, admin)

    assert json_response(json_post(conn, "/api/deploy/claim", %{}), 401)

    mismatch =
      build_conn()
      |> bearer("test-deployer-token")
      |> json_post("/api/deploy/claim", %{commit_sha: "dddddddddddddddddddddddddddddddddddddddd"})
      |> json_response(409)

    assert mismatch["error"] == "sha_mismatch"

    claimed =
      build_conn()
      |> bearer("test-deployer-token")
      |> json_post("/api/deploy/claim", %{commit_sha: @sha})
      |> json_response(200)

    assert claimed["commit_sha"] == @sha
    assert claimed["ticket"]
    assert claimed["branch"] == "main"
    assert claimed["target_app"] == "notingen"
    assert {:ok, _} = DeployGate.verify_ticket(claimed["ticket"], @sha)

    again =
      build_conn()
      |> bearer("test-deployer-token")
      |> json_post("/api/deploy/claim", %{})
      |> json_response(404)

    assert again["error"] == "none_available"
  end

  test "expired approved request cannot be claimed", %{admin: admin} do
    {:ok, request} =
      DeployGate.create_request(
        %{"branch" => "main", "commit_sha" => @sha, "title" => "Expire"},
        "bot"
      )

    {:ok, approved, _} = DeployGate.approve(request.id, admin)
    past = DateTime.utc_now() |> DateTime.add(-30, :second) |> DateTime.truncate(:second)

    approved
    |> Ecto.Changeset.change(%{expires_at: past})
    |> EAnyPanel.Repo.update!()

    expired =
      build_conn()
      |> bearer("test-deployer-token")
      |> json_post("/api/deploy/claim", %{})
      |> json_response(404)

    assert expired["error"] == "none_available"
    assert DeployGate.get(request.id).status == "expired"
  end

  test "deployer reports running and succeeded", %{admin: admin} do
    {:ok, request} =
      DeployGate.create_request(
        %{"branch" => "main", "commit_sha" => @sha, "title" => "Report"},
        "bot"
      )

    {:ok, _, _} = DeployGate.approve(request.id, admin)

    claimed =
      build_conn()
      |> bearer("test-deployer-token")
      |> json_post("/api/deploy/claim", %{})
      |> json_response(200)

    running =
      build_conn()
      |> bearer("test-deployer-token")
      |> json_post("/api/deploy/requests/#{claimed["request_id"]}/report", %{
        status: "running",
        result_log: "started"
      })
      |> json_response(200)

    assert running["request"]["status"] == "running"

    done =
      build_conn()
      |> bearer("test-deployer-token")
      |> json_post("/api/deploy/requests/#{claimed["request_id"]}/report", %{
        status: "succeeded",
        backup_path: "tmp/deploy-backup/x.sql.gz",
        rollback_image: "e-any-panel:before-x",
        result_log: "ok"
      })
      |> json_response(200)

    assert done["request"]["status"] == "succeeded"
    assert done["request"]["backup_path"] == "tmp/deploy-backup/x.sql.gz"
  end
end
