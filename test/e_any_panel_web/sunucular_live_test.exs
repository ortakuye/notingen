defmodule EAnyPanelWeb.SunucularLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Infra}

  defp admin! do
    Accounts.create_user!(%{
      email: "srv#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "lists seeded Kimsufi and opens host detail with connect actions", %{conn: conn} do
    user = admin!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, view, _} = live(conn, ~p"/admin/notingen/sunucular")
    assert has_element?(view, "#servers-home")
    assert has_element?(view, "#servers-list")

    [host | _] = Infra.list_hosts(user.id)
    assert host.name == "Kimsufi"
    assert length(host.services) >= 8

    {:ok, detail, _} = live(conn, ~p"/admin/notingen/sunucular/#{host.id}")
    assert has_element?(detail, "#server-detail-#{host.id}")
    assert has_element?(detail, "#server-resources")
    assert has_element?(detail, "#open-netdata")
    assert has_element?(detail, "#open-portainer")
    assert has_element?(detail, "#server-services")
    assert has_element?(detail, "#service-group-izleme")
    assert has_element?(detail, "#ssh-form")
    assert has_element?(detail, "#server-md-mirror")
    assert has_element?(detail, "#server-md-pick-folder")

    panel = Enum.find(host.services, &(&1.name == "e-any-panel"))
    assert panel
    assert has_element?(detail, "#service-open-#{panel.id}")
  end

  test "saving SSH builds copyable command", %{conn: conn} do
    user = admin!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    [host | _] = Infra.ensure_defaults!(user.id)

    {:ok, view, _} = live(conn, ~p"/admin/notingen/sunucular/#{host.id}")

    view
    |> form("#ssh-form", host: %{ssh_host: "10.0.0.1", ssh_user: "ubuntu", ssh_port: "2091"})
    |> render_submit()

    assert has_element?(view, "#ssh-command-text", "ssh -p 2091 ubuntu@10.0.0.1")
    assert has_element?(view, "#copy-ssh")
  end

  test "Me menu exposes Servers", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: admin!().id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(view, "#more-servers", "Servers")
    assert has_element?(view, "#desktop-nav-servers", "Servers")
  end
end
