defmodule EAnyPanelWeb.ApprovalsLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, PersonalPasswords, VaultRequests}

  test "approval card shows agent purpose and never renders secret", %{conn: conn} do
    user =
      Accounts.create_user!(%{
        email: "appr#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _} =
      PersonalPasswords.create(user.id, %{
        "title" => "Bank",
        "password" => "TOP-SECRET-XYZ",
        "username" => "u"
      })

    {:ok, req} =
      VaultRequests.create(
        user.id,
        %{
          "item" => "Bank",
          "purpose" => "Ödeme API",
          "scope" => "use",
          "target" => "https://pay.example/charge"
        },
        %{"agent_name" => "claude-agent"}
      )

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, html} = live(conn, "/admin/approvals")
    refute html =~ "TOP-SECRET-XYZ"
    assert has_element?(view, "#approvals-home")
    assert has_element?(view, "#vault-audit")
    assert has_element?(view, "#approval-#{req.id}")

    view |> element("#approval-#{req.id} button") |> render_click()
    assert has_element?(view, "#approval-card")
    assert has_element?(view, "#approval-card", "claude-agent")
    assert has_element?(view, "#approval-card", "Ödeme API")
    assert has_element?(view, "#approve-once")
    assert has_element?(view, "#deny-request")
    assert has_element?(view, "#approval-quorum")
    assert has_element?(view, "#approval-approvers")
    refute render(view) =~ "TOP-SECRET-XYZ"

    view
    |> element("#approval-pin-form")
    |> render_change(%{"pin" => "1234"})

    html = view |> element("#approve-once") |> render_click()

    assert html =~ "Onaylandı" or html =~ "brokered" or
             not has_element?(view, "#approval-#{req.id}")

    refute render(view) =~ "TOP-SECRET-XYZ"
  end
end
