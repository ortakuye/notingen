defmodule EAnyPanelWeb.NodeInfoControllerTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.Node

  setup do
    original = Application.get_env(:e_any_panel, Node, [])
    on_exit(fn -> Application.put_env(:e_any_panel, Node, original) end)
    :ok
  end

  test "GET /api/node/info is public and secret-free", %{conn: conn} do
    conn = get(conn, "/api/node/info")
    body = json_response(conn, 200)

    assert body["ok"] == true
    assert body["product"] == "NOTINGEN"
    assert is_binary(body["node_name"])
    assert body["deployment_mode"] in ["full", "isolated", "modular"]
    assert is_list(body["enabled_modules"])
    refute Map.has_key?(body, "users")
    refute Map.has_key?(body, "password")
    refute Map.has_key?(body, "secret")
    refute Map.has_key?(body, "token")
    refute inspect(body) =~ "CLOAK"
  end

  test "GET /healthz reports node name and mode", %{conn: conn} do
    conn = get(conn, "/healthz")
    body = json_response(conn, 200)
    assert body["ok"] == true
    assert is_binary(body["node_name"])
    assert is_binary(body["deployment_mode"])
  end

  test "isolated node advertises only enabled modules", %{conn: conn} do
    Application.put_env(:e_any_panel, Node,
      name: "laptop-onay",
      deployment_mode: "isolated",
      enabled_modules: ["onay"]
    )

    body = conn |> get("/api/node/info") |> json_response(200)
    assert body["node_name"] == "laptop-onay"
    assert body["deployment_mode"] == "isolated"
    assert body["enabled_modules"] == ["onay"]
    refute body["all_modules"]
  end
end
