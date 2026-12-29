defmodule EAnyPanelWeb.ModulesLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Capabilities}

  defp user! do
    Accounts.create_user!(%{
      email: "mod#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "notes home stays uncluttered and modules page toggles", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, html} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#notes-home")
    refute html =~ "NODEINGEN"
    refute has_element?(home, "#nodeingen-panel")
    refute has_element?(home, "#modules-home")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/moduller")
    assert has_element?(view, "#modules-home")
    assert has_element?(view, "#module-live_triggers")
    assert has_element?(view, "#module-akis")
    assert has_element?(view, "#module-toggle-guest_approvals", "Kapalı")
    refute has_element?(view, "#akis-module-panel")

    view |> element("#module-toggle-guest_approvals") |> render_click()
    assert has_element?(view, "#module-toggle-guest_approvals", "Açık")
    assert Capabilities.enabled?(user.id, "guest_approvals")
  end

  test "node panel appears only after nodeingen_proofs is enabled", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/moduller")
    refute has_element?(view, "#nodeingen-panel")

    view |> element("#module-toggle-nodeingen_proofs") |> render_click()
    assert has_element?(view, "#nodeingen-panel")
    assert has_element?(view, "#nodeingen-did")
    assert has_element?(view, "#proof-verify-form")
  end

  test "SAP webhook examples stay hidden until erp_webhooks is enabled", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, home, html} = live(conn, ~p"/admin/notingen")
    refute html =~ "CL_HTTP_CLIENT"
    refute has_element?(home, "#erp-webhooks-panel")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/moduller")
    refute has_element?(view, "#erp-webhooks-panel")

    view |> element("#module-toggle-erp_webhooks") |> render_click()
    assert has_element?(view, "#erp-webhooks-panel")
    assert has_element?(view, "#sap-curl-example")
    assert has_element?(view, "#sap-abap-example")
    html = render(view)
    assert html =~ "POST"
    assert html =~ "/api/approvals"
    assert html =~ "CL_HTTP_CLIENT"
    refute html =~ "{@sap_curl}"
    refute html =~ "{@sap_abap}"
    assert has_element?(view, "#sap-f110-preset")

    view |> element("#sap-f110-preset") |> render_click()
    assert has_element?(view, "#sap-f110-created")
  end
end
