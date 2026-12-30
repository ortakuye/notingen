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
    refute has_element?(home, "#active-nav-football")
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
    assert has_element?(home, "#active-nav-football")
    assert has_element?(home, "#active-nav-fitness")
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
    assert has_element?(move, "#move-attempt-form-capture")
    assert has_element?(move, "#today-attempt-form") == false

    {:ok, first, first_html} = live(conn, ~p"/admin/notingen/gelisim/hareket/ilk-dokunus")
    assert has_element?(first, "#move-diagram-ilk-dokunus")
    assert first_html =~ "/images/gelisim/futbol/moves/ilk-dokunus.jpg"
    refute has_element?(first, "#move-youtube-preview")
    assert has_element?(first, "#move-youtube-fallback")

    {:ok, league, _} = live(conn, ~p"/admin/notingen/gelisim/lig")
    assert has_element?(league, "#idol-league")
    assert has_element?(league, "#weekly-challenge")
  end

  test "idol path hero, struggle reminder, stars and futbol note", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    refute has_element?(home, "#futbol-reminder-strip")

    {:ok, view, html} = live(conn, ~p"/admin/notingen/gelisim")
    assert has_element?(view, "#idol-path-picker")
    assert has_element?(view, "#idol-path-genel")
    assert has_element?(view, "#idol-path-arda_guler")
    assert has_element?(view, "#idol-path-cristiano_ronaldo")
    assert has_element?(view, "#today-task")
    assert has_element?(view, "#today-task-done")
    assert has_element?(view, "#today-task-struggle")
    assert has_element?(view, "#weak-foot-checkin")
    assert has_element?(view, "#skill-node-ilk-dokunus")

    view |> element("#idol-path-arda_guler") |> render_click()
    assert has_element?(view, "#today-task-title", "Sol ayak tabanla top çekme")
    assert has_element?(view, "#today-task-visual")
    assert render(view) =~ "/images/gelisim/futbol/moves/taban-cekme.jpg"
    refute html =~ "kırık"

    view
    |> form("#today-task-form", %{"note" => "zorlandım notu", "save_note" => "true"})
    |> render_submit(%{"intent" => "struggle", "node_id" => "arda-l1-taban"})

    assert has_element?(view, "#today-task-easier")
    assert has_element?(view, "#reminder-queue")
    assert has_element?(view, "#reminder-arda-l1-taban")
    assert has_element?(view, "#reminder-arda-l1-taban-1")
    view |> element("#reminder-arda-l1-taban-2") |> render_click()

    view
    |> form("#today-task-form", %{
      "note" => "Sol ayakla 7 tane üst üste yaptım",
      "save_note" => "true"
    })
    |> render_submit(%{"intent" => "done", "node_id" => "arda-l1-taban"})

    assert has_element?(view, "#today-task-stars")
    assert render(view) =~ "★"

    notes = EAnyPanel.Hub.list(user.id, "note", "Futbol", "")
    assert Enum.any?(notes, &(&1.body =~ "Sol ayakla 7 tane"))

    view |> element("#weak-foot-checkin") |> render_click()
    assert has_element?(view, "#weak-foot-copy", "Kaldığın yerden devam!")

    view |> element("#idol-path-genel") |> render_click()
    assert has_element?(view, "#skill-unit-u1")
    assert has_element?(view, "#skill-node-ilk-dokunus")
    assert has_element?(view, "#skill-unit-u5")
  end

  test "due futbol reminder appears on notes home only when module is on", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    {:ok, _} = EAnyPanel.SkillPath.ensure_profile(user.id)
    {:ok, _} = EAnyPanel.SkillPath.choose_idol_path(user.id, "arda_guler")

    {:ok, payload} =
      EAnyPanel.SkillPath.mark_move_struggle(user.id, "arda-l1-taban", %{
        "reminder_interval_days" => "1"
      })

    past = DateTime.utc_now() |> DateTime.add(-120, :second) |> DateTime.truncate(:second)

    payload.progress
    |> Ecto.Changeset.change(%{next_reminder_at: past})
    |> EAnyPanel.Repo.update!()

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#notes-home")
    assert has_element?(home, "#futbol-reminder-strip")
    assert has_element?(home, "#quick-capture")
  end

  test "fitness track, environments, 1-rep start, struggle and note", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, view, _} = live(conn, ~p"/admin/notingen/gelisim")
    assert has_element?(view, "#skill-track-picker")
    assert has_element?(view, "#skill-track-football")
    assert has_element?(view, "#skill-track-fitness")
    assert has_element?(view, "#idol-path-picker")
    assert has_element?(view, "#skill-node-ilk-dokunus")

    view |> element("#skill-track-fitness") |> render_click()
    assert has_element?(view, "#fitness-path-picker")
    assert has_element?(view, "#idol-path-fitness_evde")
    assert has_element?(view, "#idol-path-fitness_park")
    assert has_element?(view, "#idol-path-fitness_salon")
    assert has_element?(view, "#today-task-title", "1 şınav")
    assert has_element?(view, "#today-task-target", "Bugünkü hedef: 1 şınav")
    assert has_element?(view, "#today-task-visual")
    assert render(view) =~ "/images/gelisim/fitness/moves/evde-sinav.jpg"
    refute render(view) =~ "/images/gelisim/fitness/moves/evde-sinav.svg"
    assert has_element?(view, "#skill-unit-cover-fitness_evde")
    assert render(view) =~ "/images/gelisim/fitness/units/fitness_evde.jpg"
    refute render(view) =~ "/images/gelisim/fitness/units/fitness_evde.svg"
    refute has_element?(view, "#weak-foot-checkin")
    refute has_element?(view, "#skill-node-ilk-dokunus")

    view
    |> form("#today-task-form", %{"note" => "1 şınav yaptım", "save_note" => "true"})
    |> render_submit(%{"intent" => "done", "node_id" => "evde-l1-sinav"})

    assert has_element?(view, "#today-task-target", "Bugünkü hedef: 2 şınav")
    assert has_element?(view, "#today-task-stars")
    assert render(view) =~ "★"

    notes = EAnyPanel.Hub.list(user.id, "note", "Fitness", "")
    assert Enum.any?(notes, &(&1.body =~ "1 şınav yaptım"))

    view
    |> form("#today-task-form", %{"note" => "zorlandım", "save_note" => "true"})
    |> render_submit(%{"intent" => "struggle", "node_id" => "evde-l1-sinav"})

    assert has_element?(view, "#today-task-easier")
    assert render(view) =~ "diz üstü"
    assert has_element?(view, "#reminder-queue")
    assert has_element?(view, "#reminder-evde-l1-sinav")
    view |> element("#reminder-evde-l1-sinav-2") |> render_click()

    view |> element("#idol-path-fitness_park") |> render_click()
    assert has_element?(view, "#today-task-target", "Bugünkü hedef: 1 bank şınavı")
    assert has_element?(view, "#skill-unit-cover-fitness_park")
    assert render(view) =~ "/images/gelisim/fitness/moves/park-bank-sinav.jpg"
    assert render(view) =~ "/images/gelisim/fitness/units/fitness_park.jpg"

    view |> element("#idol-path-fitness_salon") |> render_click()
    assert has_element?(view, "#today-task-target", "Bugünkü hedef: 1 set · 1 tekrar hafif itiş")
    assert has_element?(view, "#skill-unit-cover-fitness_salon")
    assert render(view) =~ "/images/gelisim/fitness/moves/salon-itis.jpg"
    assert render(view) =~ "/images/gelisim/fitness/units/fitness_salon.jpg"

    {:ok, move, html} = live(conn, ~p"/admin/notingen/gelisim/hareket/salon-itis")
    assert has_element?(move, "#move-card-salon-itis")
    assert has_element?(move, "#move-diagram-salon-itis")
    assert html =~ "/images/gelisim/fitness/moves/salon-itis.jpg"
    refute html =~ "/images/gelisim/fitness/moves/salon-itis.svg"
    assert has_element?(move, "#move-youtube-preview")
    assert has_element?(move, "#move-youtube-thumb")
    assert has_element?(move, "#move-youtube-embed")
    assert html =~ "https://img.youtube.com/vi/2wFMkurVmrQ/hqdefault.jpg"
    assert html =~ "https://www.youtube-nocookie.com/embed/2wFMkurVmrQ"

    {:ok, sinav, sinav_html} = live(conn, ~p"/admin/notingen/gelisim/hareket/evde-sinav")
    assert has_element?(sinav, "#move-diagram-evde-sinav")
    assert sinav_html =~ "/images/gelisim/fitness/moves/evde-sinav.jpg"
    assert has_element?(sinav, "#move-youtube-preview")
    assert sinav_html =~ "https://img.youtube.com/vi/RyzxRrBHn7k/hqdefault.jpg"

    view2 = elem(live(conn, ~p"/admin/notingen/gelisim"), 1)
    view2 |> element("#skill-track-football") |> render_click()
    assert has_element?(view2, "#idol-path-picker")
    assert has_element?(view2, "#idol-path-genel")
    assert has_element?(view2, "#idol-path-arda_guler")
    assert has_element?(view2, "#skill-node-ilk-dokunus")
    assert has_element?(view2, "#weak-foot-checkin")
    assert has_element?(view2, "#nutrition-home")
    assert has_element?(view2, "#skill-open-nutrition")
    assert has_element?(view2, "#today-attempt-form")
  end

  test "football nutrition tips, idol hint, daily checks and note", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    refute has_element?(home, "#nutrition-panel")

    {:ok, view, html} = live(conn, ~p"/admin/notingen/gelisim")
    assert has_element?(view, "#skill-open-nutrition")
    assert has_element?(view, "#nutrition-home")
    assert has_element?(view, "#nutrition-check-water")
    refute html =~ "kalori"
    refute html =~ "diyet"

    view |> element("#nutrition-check-water") |> render_click()
    assert has_element?(view, "#nutrition-check-water.is-done")
    assert has_element?(view, "#nutrition-home-progress", "Güzel gidiyor")

    {:ok, nutrition, nutrition_html} = live(conn, ~p"/admin/notingen/gelisim/beslenme")
    assert has_element?(nutrition, "#nutrition-panel")
    assert has_element?(nutrition, "#nutrition-idol-tip")
    assert has_element?(nutrition, "#nutrition-cat-antrenman-oncesi")
    assert has_element?(nutrition, "#nutrition-cat-antrenman-sonrasi")
    assert has_element?(nutrition, "#nutrition-cat-mac-gunu")
    assert has_element?(nutrition, "#nutrition-cat-su-uyku")
    assert has_element?(nutrition, "#nutrition-cat-dikkat")
    assert has_element?(nutrition, "#nutrition-check-water.is-done")
    refute nutrition_html =~ "kalori"
    refute nutrition_html =~ "kilo"
    refute nutrition_html =~ "diyet"
    refute nutrition_html =~ "supplement"

    {:ok, path, _} = live(conn, ~p"/admin/notingen/gelisim")
    path |> element("#idol-path-arda_guler") |> render_click()
    {:ok, arda, _} = live(conn, ~p"/admin/notingen/gelisim/beslenme")
    assert has_element?(arda, "#nutrition-idol-tip-body", "Çeviklik")

    path |> element("#idol-path-cristiano_ronaldo") |> render_click()
    {:ok, ronaldo, _} = live(conn, ~p"/admin/notingen/gelisim/beslenme")
    assert has_element?(ronaldo, "#nutrition-idol-tip-body", "zıplama")

    ronaldo |> element("#nutrition-check-produce") |> render_click()
    ronaldo |> element("#nutrition-check-meal") |> render_click()
    assert has_element?(ronaldo, "#nutrition-progress", "Süper")

    ronaldo
    |> form("#nutrition-note-form", %{"note" => "Bugün erken uyudum"})
    |> render_submit()

    assert has_element?(ronaldo, "#nutrition-note-1")
    refute render(ronaldo) =~ "Bugün erken uyudum"

    notes = EAnyPanel.Hub.list(user.id, "note", "Futbol", "")
    assert Enum.any?(notes, &(&1.body =~ "Bugün erken uyudum"))

    {:ok, fitness, _} = live(conn, ~p"/admin/notingen/gelisim")
    fitness |> element("#skill-track-fitness") |> render_click()
    assert has_element?(fitness, "#nutrition-home")
    assert has_element?(fitness, "#skill-open-nutrition")

    {:ok, fitness_nutrition, fitness_html} = live(conn, ~p"/admin/notingen/gelisim/beslenme")
    assert has_element?(fitness_nutrition, "#nutrition-activity", "Fitness")
    assert has_element?(fitness_nutrition, "#nutrition-cat-dinlenme")
    refute fitness_html =~ "kalori"
    fitness_nutrition |> element("#nutrition-check-water") |> render_click()
    assert has_element?(fitness_nutrition, "#nutrition-check-water.is-done")
  end

  test "upload form, pending review, role badge and AI request", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    {:ok, _} = EAnyPanel.SkillPath.ensure_profile(user.id)
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen/gelisim")
    assert has_element?(home, "#today-attempt-form")
    assert has_element?(home, "#today-attempt-form-capture")

    {:ok, attempt} =
      EAnyPanel.SkillPath.submit_attempt(user.id, "trivela", %{
        "youtube_url" => "https://www.youtube.com/watch?v=0jrcJv1xhvE",
        "player_note" => "Trivela denemesi"
      })

    {:ok, home2, _} = live(conn, ~p"/admin/notingen/gelisim")
    assert has_element?(home2, "#pending-submissions")

    {:ok, review, _} = live(conn, ~p"/admin/notingen/gelisim/inceleme")
    assert has_element?(review, "#skill-review")
    assert has_element?(review, "#review-#{attempt.id}")
    assert has_element?(review, "#review-youtube-#{attempt.id}")
    assert has_element?(review, "#review-role-#{attempt.id}-antrenor")
    assert has_element?(review, "#review-role-#{attempt.id}-veli")
    assert has_element?(review, "#review-ai-#{attempt.id}")

    review |> element("#review-ai-#{attempt.id}") |> render_click()
    assert has_element?(review, "#review-ai-wait-#{attempt.id}")

    review
    |> form("#review-form-#{attempt.id}", %{
      "stars" => "3",
      "feedback" => "Harika",
      "reviewer_role" => "antrenor"
    })
    |> render_submit(%{"decision" => "approved", "attempt_id" => "#{attempt.id}"})

    {:ok, review2, _} = live(conn, ~p"/admin/notingen/gelisim/inceleme")
    assert has_element?(review2, "#review-badge-#{attempt.id}", "Antrenör Onaylı")
  end
end
