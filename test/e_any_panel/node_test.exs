defmodule EAnyPanel.NodeTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Node}

  setup do
    original = Application.get_env(:e_any_panel, Node, [])

    on_exit(fn ->
      Application.put_env(:e_any_panel, Node, original)
    end)

    user =
      Accounts.create_user!(%{
        email: "node#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    %{user: user}
  end

  test "defaults stay full and expose no secrets" do
    info = Node.info()
    assert info.ok
    assert info.deployment_mode == "full"
    assert info.product == "NOTINGEN"
    assert "onay" in info.enabled_modules
    refute Map.has_key?(info, :secret)
    refute inspect(info) =~ "CLOAK"
  end

  test "isolated onay node enables only approval module" do
    Application.put_env(:e_any_panel, Node,
      name: "sirket-onay",
      deployment_mode: "isolated",
      enabled_modules: ["onay"]
    )

    assert Node.name() == "sirket-onay"
    assert Node.module_enabled?("onay")
    refute Node.module_enabled?("notes")
    assert Node.home_path() == "/admin/approvals"
    assert Node.mode_label() == "Seçili Modüller"
  end

  test "parses aliases and rejects unknown module names" do
    assert Node.parse_modules("approvals, notes") == ["onay", "notes"]
    assert Node.canonical_module("sirket_onay") == "onay"
    assert Node.canonical_module("nope") == nil
  end

  test "saves a remote onay route and builds the target url", %{user: user} do
    assert {:ok, route} =
             Node.put_route(user.id, "onay", %{
               "placement" => "remote",
               "remote_base_url" => "https://onay.sirket.example/"
             })

    assert route.remote_base_url == "https://onay.sirket.example"

    assert Node.remote_target(user.id, "/admin/approvals") ==
             "https://onay.sirket.example/admin/approvals"
  end

  test "rejects credential URLs and metadata hosts", %{user: user} do
    assert {:error, :invalid_url} =
             Node.put_route(user.id, "onay", %{
               "placement" => "remote",
               "remote_base_url" => "https://user:pass@onay.example"
             })

    assert {:error, :blocked_url} = Node.normalize_base_url("http://169.254.169.254")
  end

  test "compose snippets stay free of real secrets" do
    full = Node.compose_snippet("full")
    onay = Node.compose_snippet("onay")
    assert full =~ "docker-compose.full.yml"
    assert onay =~ "docker-compose.module-only.yml"
    refute full =~ "SECRET_KEY_BASE="
    refute onay =~ "postgres://"
  end
end
