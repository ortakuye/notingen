defmodule EAnyPanelWeb.DeployLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias EAnyPanel.{Accounts, DeployGate}

  @sha "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee"

  defp admin! do
    Accounts.create_user!(%{
      email: "deploylv#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "admin sees pending card, pill, and can reject", %{conn: conn} do
    admin = admin!()
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})

    {:ok, request} =
      DeployGate.create_request(
        %{
          "branch" => "main",
          "commit_sha" => @sha,
          "title" => "Mobil onay",
          "summary" => "kısa",
          "has_migrations" => true
        },
        "bot"
      )

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#deploy-pending-pill")
    assert has_element?(home, "#notes-home")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/deploy")
    assert has_element?(view, "#deploy-home")
    assert has_element?(view, "#deploy-card-#{request.id}")
    assert has_element?(view, "#deploy-migrations-#{request.id}")
    assert has_element?(view, "#deploy-approve-#{request.id}")
    assert has_element?(view, "#deploy-reject-#{request.id}")
    assert has_element?(view, "#deploy-commit-#{request.id}")

    view |> element("#deploy-reject-#{request.id}") |> render_click()
    refute has_element?(view, "#deploy-card-#{request.id}")
    assert has_element?(view, "#deploy-history-#{request.id}")
    assert has_element?(view, "#deploy-status-#{request.id}", "Reddedildi")
    assert DeployGate.get(request.id).status == "rejected"
  end

  test "admin can create a dry-run and approve it", %{conn: conn} do
    admin = admin!()
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    refute has_element?(home, "#deploy-pending-pill")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/deploy")
    view |> form("#deploy-dry-run-form") |> render_submit()

    pending = DeployGate.list_pending()
    assert length(pending) == 1
    request = hd(pending)
    assert request.requested_by == "deneme"
    assert has_element?(view, "#deploy-approve-#{request.id}")

    view |> element("#deploy-approve-#{request.id}") |> render_click()
    assert DeployGate.get(request.id).status == "approved"
    assert has_element?(view, "#deploy-status-#{request.id}", "Onaylandı")
    assert {:error, :none_available} = DeployGate.claim()
  end

  test "guest cannot open the deploy gate", %{conn: conn} do
    {:ok, guest} = Accounts.create_guest_user()
    conn = Plug.Test.init_test_session(conn, %{user_id: guest.id})

    assert {:error, {:redirect, %{to: "/admin/notingen"}}} =
             live(conn, ~p"/admin/notingen/deploy")
  end
end
