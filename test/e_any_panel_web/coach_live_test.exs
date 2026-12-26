defmodule EAnyPanelWeb.CoachLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Capabilities, Coach}

  defp user! do
    Accounts.create_user!(%{
      email: "coachlv#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "coach screen stays closed while module is off", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    assert {:error, {:redirect, %{to: "/admin/notingen/moduller"}}} =
             live(conn, ~p"/admin/notingen/gelisim/antrenor")
  end

  test "coach can add players, paste a list, give homework and mark status", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, path, _} = live(conn, ~p"/admin/notingen/gelisim")
    assert has_element?(path, "#coach-open")
    assert has_element?(path, "#skill-open-coach")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/gelisim/antrenor")
    assert has_element?(view, "#coach-home")
    assert has_element?(view, "#coach-roster-name")
    assert has_element?(view, "#coach-role-antrenor")
    assert has_element?(view, "#coach-invite-link")
    assert has_element?(view, "#coach-member-form")
    assert has_element?(view, "#coach-paste-form")
    assert has_element?(view, "#coach-homework-form")
    assert has_element?(view, "#coach-filter-all")

    view
    |> form("#coach-member-form", %{"member" => %{"name" => "Ali", "jersey_no" => "10"}})
    |> render_submit()

    {:ok, members} = Coach.list_members(user.id)
    ali = Enum.find(members, &(&1.name == "Ali"))
    assert ali
    assert has_element?(view, "#coach-member-#{ali.id}")

    view
    |> form("#coach-paste-form", %{"paste" => %{"text" => "Efe #7\nKerem #4"}})
    |> render_submit()

    {:ok, members} = Coach.list_members(user.id)
    assert length(members) == 3

    view
    |> form("#coach-homework-form", %{
      "homework" => %{
        "title" => "Günde 5 dk sol ayak duvar pası",
        "save_note" => "true"
      }
    })
    |> render_submit()

    {:ok, [batch | _]} = Coach.list_assignments(user.id)
    row = hd(batch.members)
    assert has_element?(view, "#coach-assignment-#{row.id}")

    view |> element("#coach-status-done-#{row.id}") |> render_click()
    {:ok, progress} = Coach.progress(user.id)
    assert progress.done_count >= 1

    view |> element("#coach-filter-pending") |> render_click()
    assert has_element?(view, "#coach-filter-pending")

    view |> element("#coach-role-ogretmen") |> render_click()
    {:ok, roster} = Coach.ensure_roster(user.id)
    assert roster.role == "ogretmen"
  end

  test "invite link opens a one-line join form", %{conn: conn} do
    owner = user!()
    {:ok, _} = Capabilities.enable(owner.id, "skill_path")
    {:ok, roster} = Coach.ensure_roster(owner.id)

    guest = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: guest.id})

    {:ok, view, _} = live(conn, ~p"/admin/notingen/davet/#{roster.invite_code}")
    assert has_element?(view, "#coach-invite")
    assert has_element?(view, "#coach-join-form")

    view
    |> form("#coach-join-form", %{"join" => %{"name" => "Efe", "role" => "oyuncu"}})
    |> render_submit()

    assert has_element?(view, "#coach-my-homework")
  end
end
