defmodule EAnyPanelWeb.SkillPathLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Capabilities}

  defp user! do
    Accounts.create_user!(%{
      email: "skilllv#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "notes home stays clean and gelisim redirects while module is off", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, html} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#notes-home")
    refute has_element?(home, "#skill-home")
    refute has_element?(home, "#more-gelisim")
    refute html =~ "Gelişim Yolu"

    {:ok, modules, _} = live(conn, ~p"/admin/notingen/moduller")
    assert has_element?(modules, "#module-skill_path")
    assert has_element?(modules, "#module-toggle-skill_path", "Kapalı")
    refute has_element?(modules, "#skill-path-panel")

    assert {:error, {:redirect, %{to: "/admin/notingen/moduller"}}} =
             live(conn, ~p"/admin/notingen/gelisim")
  end

  test "enabled module shows path, profile, idol, workout, move and log", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#more-gelisim")
    assert has_element?(home, "#notes-home")
    refute has_element?(home, "#skill-path")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/gelisim")
    assert has_element?(view, "#skill-home")
    assert has_element?(view, "#skill-hud")
    assert has_element?(view, "#skill-path")
    assert has_element?(view, "#skill-node-ilk-dokunus")
    assert has_element?(view, "#skill-quick-log")
    assert has_element?(view, "#skill-unit-u1")
    assert has_element?(view, "#skill-path-hero")
    assert has_element?(view, "#skill-path-progress")
    assert has_element?(view, "#skill-unit-cover-u1")
    assert has_element?(view, "#skill-unit-cover-u5")

    view |> form("#skill-quick-log", %{"log" => %{"note" => "10 dk pas"}}) |> render_submit()
    assert has_element?(view, "#skill-recent-notes")

    {:ok, profile, _} = live(conn, ~p"/admin/notingen/gelisim/profil")
    assert has_element?(profile, "#skill-profile-form")

    profile
    |> form("#skill-profile-form",
      profile: %{
        "birth_year" => "2016",
        "height_cm" => "141",
        "weight_kg" => "35",
        "position" => "kanat",
        "dominant_foot" => "sag",
        "weekly_hours_club" => "3",
        "weekly_hours_individual" => "1"
      }
    )
    |> render_submit()

    assert has_element?(profile, "#skill-history")
    assert has_element?(profile, "#player-card")

    {:ok, idols, _} = live(conn, ~p"/admin/notingen/gelisim/idoller")
    assert has_element?(idols, "#idol-card-arda-guler")
    idols |> element("#idol-card-lionel-messi") |> render_click()
    assert has_element?(idols, "#idol-compare")
    assert has_element?(idols, "#idol-proximity")

    {:ok, workout, _} = live(conn, ~p"/admin/notingen/gelisim/antrenman")
    workout |> element("#env-home") |> render_click()
    workout |> element("#dur-15") |> render_click()
    workout |> element("#workout-generate") |> render_click()
    assert has_element?(workout, "#workout-session")
    workout |> element("#workout-complete") |> render_click()

    {:ok, move, html} = live(conn, ~p"/admin/notingen/gelisim/hareket/trivela")
    assert has_element?(move, "#move-card-trivela")
    assert has_element?(move, "#move-diagram-trivela")
    assert has_element?(move, "#move-youtube-preview")
    assert has_element?(move, "#move-youtube-thumb")
    assert html =~ "/images/gelisim/futbol/moves/trivela.jpg"
    assert html =~ "https://img.youtube.com/vi/0jrcJv1xhvE/hqdefault.jpg"
    assert has_element?(move, "#move-youtube-fallback")
    assert has_element?(move, "#move-attempt-form")

    {:ok, first, first_html} = live(conn, ~p"/admin/notingen/gelisim/hareket/ilk-dokunus")
    assert has_element?(first, "#move-diagram-ilk-dokunus")
    assert first_html =~ "/images/gelisim/futbol/moves/ilk-dokunus.jpg"
    refute has_element?(first, "#move-youtube-preview")
    assert has_element?(first, "#move-youtube-fallback")

    {:ok, league, _} = live(conn, ~p"/admin/notingen/gelisim/lig")
    assert has_element?(league, "#idol-league")
    assert has_element?(league, "#weekly-challenge")
  end
end
