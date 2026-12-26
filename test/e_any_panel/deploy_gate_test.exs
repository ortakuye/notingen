defmodule EAnyPanel.DeployGateTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, DeployGate, Repo}
  alias EAnyPanel.DeployGate.Request

  @sha "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  @other_sha "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

  defp admin! do
    Accounts.create_user!(%{
      email: "deploy#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  defp pending!(attrs \\ %{}) do
    {:ok, request} =
      DeployGate.create_request(
        Map.merge(
          %{
            "branch" => "main",
            "commit_sha" => @sha,
            "title" => "Kapı testi",
            "summary" => "özet",
            "risk_level" => "low"
          },
          attrs
        ),
        "bot"
      )

    request
  end

  test "creates a pending request and ignores a requested approved status" do
    {:ok, request} =
      DeployGate.create_request(
        %{
          "branch" => "main",
          "commit_sha" => @sha,
          "title" => "Bekle",
          "status" => "approved"
        },
        "bot"
      )

    assert request.status == "pending"
    assert request.commit_sha == @sha
    assert request.target_app == "notingen"
  end

  test "rejects a short SHA" do
    assert {:error, changeset} =
             DeployGate.create_request(
               %{"branch" => "main", "commit_sha" => "abc", "title" => "Kısa"},
               "bot"
             )

    assert "must be a 40-character git SHA" in errors_on(changeset).commit_sha
  end

  test "only a registered admin can approve or reject" do
    request = pending!()

    viewer =
      Accounts.create_user!(%{
        email: "viewer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    assert {:error, :forbidden} = DeployGate.approve(request.id, viewer)
    assert {:error, :forbidden} = DeployGate.reject(request.id, viewer)

    admin = admin!()
    assert {:ok, approved, ticket} = DeployGate.approve(request.id, admin)
    assert approved.status == "approved"
    assert approved.ticket_jti
    assert approved.expires_at
    assert {:ok, claims} = DeployGate.verify_ticket(ticket, @sha)
    assert claims.commit_sha == @sha
  end

  test "claim is atomic, single-use, SHA-bound, and skips dry-run" do
    admin = admin!()
    {:ok, dry} = DeployGate.create_dry_run()
    {:ok, _, _} = DeployGate.approve(dry.id, admin)

    live = pending!()
    {:ok, approved, ticket} = DeployGate.approve(live.id, admin)

    assert {:error, :sha_mismatch} = DeployGate.claim(%{"commit_sha" => @other_sha})
    assert {:ok, payload} = DeployGate.claim(%{"commit_sha" => @sha})
    assert payload.commit_sha == @sha
    assert payload.ticket
    assert payload.request.id == approved.id
    assert {:error, :none_available} = DeployGate.claim()

    consumed = Repo.get!(Request, approved.id)
    assert consumed.ticket_consumed_at
    assert {:error, :sha_mismatch} = DeployGate.verify_ticket(ticket, @other_sha)
    assert {:ok, _} = DeployGate.verify_ticket(payload.ticket, @sha)
  end

  test "expired tickets cannot be claimed or verified" do
    admin = admin!()
    request = pending!()
    {:ok, approved, ticket} = DeployGate.approve(request.id, admin)

    past = DateTime.utc_now() |> DateTime.add(-60, :second) |> DateTime.truncate(:second)

    approved
    |> Ecto.Changeset.change(%{expires_at: past})
    |> Repo.update!()

    assert {:error, :expired} = DeployGate.verify_ticket(ticket, @sha)
    assert {:error, :none_available} = DeployGate.claim()
    assert Repo.get!(Request, approved.id).status == "expired"

    expired_ticket =
      EAnyPanel.DeployGate.Ticket.sign("test-deploy-gate-secret", %{
        jti: "expired-jti",
        request_id: approved.id,
        commit_sha: @sha,
        branch: "main",
        target_app: "notingen",
        exp: DateTime.to_unix(past)
      })

    assert {:error, :expired} =
             EAnyPanel.DeployGate.Ticket.verify("test-deploy-gate-secret", expired_ticket, @sha)
  end

  test "report writes bounded redacted status after claim" do
    admin = admin!()
    request = pending!()
    {:ok, _, _} = DeployGate.approve(request.id, admin)
    {:ok, payload} = DeployGate.claim()

    assert {:error, :not_claimed} =
             DeployGate.report(pending!().id, %{"status" => "running"})

    assert {:ok, running} =
             DeployGate.report(payload.request.id, %{
               "status" => "running",
               "result_log" => "Authorization: Bearer eany_secretvalue"
             })

    assert running.status == "running"
    refute running.result_log =~ "eany_secretvalue"

    assert {:ok, done} =
             DeployGate.report(payload.request.id, %{
               "status" => "succeeded",
               "backup_path" => "/tmp/deploy-backup/before.sql.gz",
               "rollback_image" => "e-any-panel:before-test",
               "result_log" => "health ok"
             })

    assert done.status == "succeeded"
    assert done.backup_path =~ "before.sql.gz"
    assert done.rollback_image =~ "before-test"
  end
end
