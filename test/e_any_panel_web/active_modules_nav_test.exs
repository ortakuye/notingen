defmodule EAnyPanelWeb.ActiveModulesNavTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Capabilities}

  defp user! do
    Accounts.create_user!(%{
      email: "actnav#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "notes home stays clean until a module is enabled", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#notes-home")
    refute has_element?(home, "#active-modules-nav")
    refute has_element?(home, "#active-nav-football")
    refute has_element?(home, "#active-nav-fitness")
    refute has_element?(home, "#active-nav-akis")
    refute has_element?(home, "#desktop-nav-football")
    assert has_element?(home, "#tab-notingen", "Notes")
    assert has_element?(home, "#tab-inbox", "Inbox")
    assert has_element?(home, "#tab-more-summary", "Me")
  end

  test "enabling skill path shows Futbol and Fitness in main nav", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, modules, _} = live(conn, ~p"/admin/notingen/moduller")
    refute has_element?(modules, "#active-modules-nav")

    modules |> element("#module-toggle-skill_path") |> render_click()
    assert has_element?(modules, "#module-toggle-skill_path", "Açık")
    assert has_element?(modules, "#active-modules-nav")
    assert has_element?(modules, "#active-nav-football", "Futbol")
    assert has_element?(modules, "#active-nav-fitness", "Fitness")
    assert has_element?(modules, "#desktop-nav-football", "Futbol")
    assert has_element?(modules, "#desktop-nav-fitness", "Fitness")

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#active-nav-football")
    assert has_element?(home, "#more-gelisim")
    refute has_element?(home, "#skill-home")

    {:ok, futbol, _} = live(conn, ~p"/admin/notingen/gelisim?pack=football")
    assert has_element?(futbol, "#skill-home")
    assert has_element?(futbol, "#skill-track-football")
    assert has_element?(futbol, "#active-nav-football")

    {:ok, fitness, _} = live(conn, ~p"/admin/notingen/gelisim?pack=fitness")
    assert has_element?(fitness, "#skill-home")
    assert has_element?(fitness, "#fitness-path-picker")
    assert has_element?(fitness, "#active-nav-fitness")
  end

  test "enabling Akis shows a one-tap main nav item and disable removes it", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, modules, _} = live(conn, ~p"/admin/notingen/moduller")
    modules |> element("#module-toggle-akis") |> render_click()
    assert has_element?(modules, "#active-nav-akis", "Akış")
    assert has_element?(modules, "#desktop-nav-akis", "Akış")

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#active-nav-akis")
    refute has_element?(home, "#akis-home")

    {:ok, akis, _} = live(conn, ~p"/admin/notingen/akis")
    assert has_element?(akis, "#akis-home")

    {:ok, modules, _} = live(conn, ~p"/admin/notingen/moduller")
    modules |> element("#module-toggle-akis") |> render_click()
    refute has_element?(modules, "#active-nav-akis")
    refute has_element?(modules, "#desktop-nav-akis")

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    refute has_element?(home, "#active-modules-nav")
    refute has_element?(home, "#more-akis")
  end

  test "config modules also appear in main nav after enable", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "guest_approvals")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#active-nav-guest_approvals", "Misafir onay")
    assert has_element?(home, "#desktop-nav-guest_approvals")
  end
end
