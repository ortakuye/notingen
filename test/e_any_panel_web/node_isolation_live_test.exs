defmodule EAnyPanelWeb.NodeIsolationLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  alias EAnyPanel.{Accounts, Node}

  setup do
    original = Application.get_env(:e_any_panel, Node, [])
    probe = Application.get_env(:e_any_panel, :node_probe_fun)

    on_exit(fn ->
      Application.put_env(:e_any_panel, Node, original)

      if probe do
        Application.put_env(:e_any_panel, :node_probe_fun, probe)
      else
        Application.delete_env(:e_any_panel, :node_probe_fun)
      end
    end)

    user =
      Accounts.create_user!(%{
        email: "iso#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    %{user: user}
  end

  test "notes home stays free of isolation chrome", %{conn: conn, user: user} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, home, html} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#notes-home")
    refute has_element?(home, "#node-isolation-home")
    refute html =~ "Sunucu ve modül ayrımı"
  end

  test "modules page links to isolation settings", %{conn: conn, user: user} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/moduller")
    assert has_element?(view, "#modules-node-isolation-link")
  end

  test "isolation page shows node mode, mapping, probe, and snippets", %{conn: conn, user: user} do
    Application.put_env(:e_any_panel, :node_probe_fun, fn _url ->
      {:ok, %{node_name: "sirket-onay", deployment_mode: "isolated", enabled_modules: ["onay"]}}
    end)

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/sunucu-ayrimi")

    assert has_element?(view, "#node-isolation-home")
    assert has_element?(view, "#node-status-card")
    assert has_element?(view, "#node-mode")
    assert has_element?(view, "#node-route-onay")
    assert has_element?(view, "#node-snippet-full-text")
    assert has_element?(view, "#node-snippet-onay-text")

    view
    |> form("#node-route-form-onay", %{
      "route" => %{
        "module_id" => "onay",
        "placement" => "remote",
        "remote_base_url" => "https://onay.sirket.example"
      }
    })
    |> render_submit()

    assert Node.remote_base_url(user.id, "onay") == "https://onay.sirket.example"

    view |> element("#node-probe-onay") |> render_click()
    assert has_element?(view, "#node-probe-result-onay")
    assert has_element?(view, "#node-open-onay")
  end

  test "approvals redirect to the mapped remote node", %{conn: conn, user: user} do
    {:ok, _} =
      Node.put_route(user.id, "onay", %{
        "placement" => "remote",
        "remote_base_url" => "https://onay.sirket.example"
      })

    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> get(~p"/admin/approvals")

    assert redirected_to(conn) == "https://onay.sirket.example/admin/approvals"
  end
end
