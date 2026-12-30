defmodule EAnyPanel.SkillPathTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, Hub, SkillPath}
  alias EAnyPanel.SkillPath.{Generator, Nutrition, Packs}

  defp user! do
    Accounts.create_user!(%{
      email: "skill#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  defp enable!(user) do
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    user
  end

  test "module stays off by default" do
    user = user!()
    refute SkillPath.enabled?(user.id)

    assert {:error, :capability_disabled} =
             SkillPath.save_profile(user.id, %{"birth_year" => "2016"})
  end

  test "football pack is data-driven and chess pack uses a different schema" do
    football = Packs.get!("football")
    chess = Packs.get!("chess")

    assert football.playable?
    refute chess.playable?
    assert length(football.moves) >= 24
    assert length(football.moves) <= 30
    assert Enum.any?(football.moves, &(&1.id == "trivela"))
    assert Enum.any?(football.units, &(&1.id == "u3"))
    assert "elo" in Enum.map(chess.profile_fields, & &1.id)
    refute "height_cm" in Enum.map(chess.profile_fields, & &1.id)
    assert Enum.any?(chess.environments, &(&1.id == "desk"))
  end

  test "football demo covers are self-hosted for every unit and move" do
    football = Packs.get!("football")
    priv = :code.priv_dir(:e_any_panel) |> to_string()

    for unit <- football.units do
      path = Path.join([priv, "static", "images", "gelisim", "futbol", "units", "#{unit.id}.jpg"])
      assert File.regular?(path), "missing unit cover #{unit.id}"
    end

    for move <- football.moves do
      path = Path.join([priv, "static", "images", "gelisim", "futbol", "moves", "#{move.id}.jpg"])
      assert File.regular?(path), "missing move cover #{move.id}"
    end
  end

  test "profile history appends when height weight or hours change" do
    user = user!() |> enable!()

    assert {:ok, _} =
             SkillPath.save_profile(user.id, %{
               "birth_year" => "2016",
               "height_cm" => "140",
               "weight_kg" => "34",
               "position" => "kanat",
               "dominant_foot" => "sag",
               "weekly_hours_club" => "3",
               "weekly_hours_individual" => "2",
               "club_school" => "Mahalle",
               "short_goal" => "İlk dokunuş"
             })

    history1 = SkillPath.history(user.id)
    assert length(history1) == 1
    assert hd(history1).metrics["height_cm"] == 140

    assert {:ok, _} = SkillPath.save_profile(user.id, %{"height_cm" => "142"})
    history2 = SkillPath.history(user.id)
    assert length(history2) == 2
    assert List.last(history2).metrics["height_cm"] == 142

    profile = SkillPath.get_profile(user.id)
    assert is_integer(profile.note_id)
    note = Hub.get!(user.id, profile.note_id)
    assert SkillPath.home_hidden_note?(note)
  end

  test "idol selection and league stay anonymous aggregates" do
    a = user!() |> enable!()
    b = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(a.id)
    {:ok, _} = SkillPath.ensure_profile(b.id)
    assert {:ok, _} = SkillPath.choose_idol(a.id, "lionel-messi")
    assert {:ok, _} = SkillPath.choose_idol(b.id, "lionel-messi")

    {:ok, _} =
      SkillPath.log_practice(a.id, %{
        "focus" => "pas",
        "duration_min" => "12",
        "energy" => "4",
        "note" => "kısa pas"
      })

    row = Enum.find(SkillPath.league(), &(&1.idol_id == "lionel-messi"))
    assert row.athlete_count == 2
    assert row.weekly_minutes >= 12
    assert row.weekly_points > 0
    refute Map.has_key?(row, :user_id)
    refute Map.has_key?(row, :email)
  end

  test "drill generator respects environment duration and idol weighting" do
    pack = Packs.get!("football")

    home =
      Generator.generate(pack,
        environment: "home",
        duration: 10,
        age: 10,
        idol_id: "lionel-messi"
      )

    club =
      Generator.generate(pack,
        environment: "club",
        duration: 45,
        age: 16,
        idol_id: "erling-haaland"
      )

    home_ids =
      home.blocks
      |> Enum.flat_map(& &1.items)
      |> Enum.map(&(&1[:move_id] || &1.move_id))
      |> Enum.reject(&is_nil/1)

    home_moves = Enum.map(home_ids, &Packs.move(pack, &1)) |> Enum.reject(&is_nil/1)
    assert Enum.all?(home_moves, &(&1.home_safe? or &1.quiet?))
    assert home.duration == 10
    assert length(club.blocks) == 3

    messi_skill =
      home.blocks
      |> Enum.find(&(&1.kind == "skill"))
      |> Map.get(:items)
      |> List.first()

    move = Packs.move(pack, messi_skill.move_id)
    assert move.axis in Packs.idol(pack, "lionel-messi").strengths or move.kind == "skill"
  end

  test "training log updates xp streak and writes a note" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)

    assert {:ok, %{log: log, profile: profile, note: note}} =
             SkillPath.log_practice(user.id, %{
               "focus" => "sut",
               "duration_min" => "15",
               "energy" => "5",
               "note" => "plase"
             })

    assert log.xp_awarded > 0
    assert profile.xp == log.xp_awarded
    assert profile.streak == 1
    assert note.kind == "note"
    assert SkillPath.home_hidden_note?(note)
  end

  test "video mastery approval awards bronze then silver" do
    athlete = user!() |> enable!()
    coach = user!()
    {:ok, _} = SkillPath.ensure_profile(athlete.id)
    {:ok, _} = SkillPath.set_reviewer(athlete.id, coach.id)

    assert {:ok, attempt} =
             SkillPath.submit_attempt(athlete.id, "trivela", %{
               "bytes" => mp4_bytes(),
               "filename" => "trivela.mp4"
             })

    assert attempt.status == "pending"
    assert attempt.activity_slug == "futbol"
    refute SkillPath.can_view_attempt?(user!().id, attempt)
    assert SkillPath.can_view_attempt?(coach.id, attempt)

    assert {:ok, reviewed} =
             SkillPath.review_attempt(coach.id, attempt.id, "passed", %{
               "reviewer_role" => "antrenor",
               "stars" => 3
             })

    assert reviewed.status == "approved"
    assert reviewed.reviewer_role == "antrenor"

    path = SkillPath.path(athlete.id)
    node = path |> Enum.flat_map(& &1.nodes) |> Enum.find(&(&1.id == "trivela"))
    assert node.badge == "bronze"
    assert node.state == "mastered"

    {:ok, attempt2} =
      SkillPath.submit_attempt(athlete.id, "trivela", %{
        "video_url" => "https://www.youtube.com/watch?v=0jrcJv1xhvE"
      })

    assert {:ok, _} = SkillPath.review_attempt(athlete.id, attempt2.id, "passed")

    node2 =
      SkillPath.path(athlete.id) |> Enum.flat_map(& &1.nodes) |> Enum.find(&(&1.id == "trivela"))

    assert node2.badge == "silver"
  end

  test "path unlocks the first node and keeps later nodes locked until practice" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)
    nodes = SkillPath.path(user.id) |> Enum.flat_map(& &1.nodes)
    first = hd(nodes)
    second = Enum.at(nodes, 1)
    assert first.state == "current"
    assert second.state == "locked"

    {:ok, _} =
      SkillPath.log_practice(user.id, %{
        "focus" => "pas",
        "duration_min" => "8",
        "energy" => "3",
        "source" => "move",
        "move_id" => first.id
      })

    nodes2 = SkillPath.path(user.id) |> Enum.flat_map(& &1.nodes)
    assert Enum.find(nodes2, &(&1.id == first.id)).state in ["completed", "mastered"]
    assert Enum.find(nodes2, &(&1.id == second.id)).state == "current"
  end

  test "idol paths are data-driven and default to the full genel curriculum" do
    football = Packs.get!("football")
    paths = Packs.idol_paths(football)
    assert Enum.map(paths, & &1.id) == ["genel", "arda_guler", "cristiano_ronaldo"]

    arda = Packs.idol_path(football, "arda_guler")
    ronaldo = Packs.idol_path(football, "cristiano_ronaldo")
    assert hd(arda.steps).title =~ "Sol ayak tabanla top çekme"
    assert hd(arda.steps).move_id == "taban-cekme"
    assert hd(ronaldo.steps).title =~ "step-over"
    assert hd(ronaldo.steps).move_id == "makas"

    priv = :code.priv_dir(:e_any_panel) |> to_string()

    for path <- [arda, ronaldo], step <- path.steps do
      assert Packs.move(football, step.move_id)

      cover =
        Path.join([priv, "static", "images", "gelisim", "futbol", "moves", "#{step.move_id}.jpg"])

      assert File.regular?(cover), "missing cover for #{step.move_id}"
    end

    user = user!() |> enable!()
    {:ok, profile} = SkillPath.ensure_profile(user.id)
    assert profile.active_idol_path == "genel"
    nodes = SkillPath.path(user.id) |> Enum.flat_map(& &1.nodes)
    assert hd(nodes).id == "ilk-dokunus"
  end

  test "choosing an idol path persists and starts with the simple starter move" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)

    assert {:ok, profile} = SkillPath.choose_idol_path(user.id, "arda_guler")
    assert profile.active_idol_path == "arda_guler"
    assert profile.idol_id == "arda-guler"

    task = SkillPath.today_task(user.id)
    assert task.step.id == "arda-l1-taban"
    assert task.step.target =~ "10 tekrar"
    units = SkillPath.path(user.id)
    assert hd(units).id == "arda_guler"
    assert hd(hd(units).nodes).id == "arda-l1-taban"

    assert {:ok, _} = SkillPath.choose_idol_path(user.id, "cristiano_ronaldo")
    assert SkillPath.today_task(user.id).step.id == "ronaldo-l1-makas"
    assert {:error, :unknown_path} = SkillPath.choose_idol_path(user.id, "lionel-messi")
  end

  test "Yaptım increments stars and unlocks the next move at 3 stars or advance" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)
    {:ok, _} = SkillPath.choose_idol_path(user.id, "arda_guler")

    assert {:ok, first} = SkillPath.mark_move_done(user.id, "arda-l1-taban")
    assert first.stars == 1
    refute first.mastered?
    assert SkillPath.today_task(user.id).step.id == "arda-l1-taban"
    assert SkillPath.today_task(user.id).can_advance?

    assert {:ok, _} = SkillPath.mark_move_done(user.id, "arda-l1-taban")
    assert {:ok, third} = SkillPath.mark_move_done(user.id, "arda-l1-taban")
    assert third.stars == 3
    assert third.mastered?
    assert SkillPath.today_task(user.id).step.id == "arda-l2-sol-kontrol"

    {:ok, _} = SkillPath.choose_idol_path(user.id, "cristiano_ronaldo")
    assert {:ok, _} = SkillPath.mark_move_done(user.id, "ronaldo-l1-makas")
    assert {:ok, _} = SkillPath.advance_move(user.id, "ronaldo-l1-makas")
    assert SkillPath.today_task(user.id).step.id == "ronaldo-l2-cift-makas"
  end

  test "Zorlandım stores struggle, easier step, cadence and due queue" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)
    {:ok, _} = SkillPath.choose_idol_path(user.id, "arda_guler")

    assert {:ok, payload} =
             SkillPath.mark_move_struggle(user.id, "arda-l1-taban", %{
               "reminder_interval_days" => "1"
             })

    assert payload.easier =~ "5 kez"
    assert payload.progress.needs_practice
    assert payload.progress.struggle_count == 1
    assert payload.progress.reminder_interval_days == 1
    assert payload.progress.next_reminder_at

    queue = SkillPath.reminder_queue(user.id)
    assert length(queue) == 1
    assert hd(queue).node_id == "arda-l1-taban"
    refute hd(queue).due?
    refute SkillPath.due_futbol_reminder(user.id)

    past = DateTime.utc_now() |> DateTime.add(-60, :second) |> DateTime.truncate(:second)

    payload.progress
    |> Ecto.Changeset.change(%{next_reminder_at: past})
    |> EAnyPanel.Repo.update!()

    due = SkillPath.reminder_queue(user.id)
    assert hd(due).due?
    banner = SkillPath.due_futbol_reminder(user.id)
    assert banner.title =~ "Sol ayak"
    assert SkillPath.today_task(user.id).due?

    assert {:ok, _} = SkillPath.set_reminder_days(user.id, "arda-l1-taban", 2)

    row =
      EAnyPanel.Repo.get_by!(EAnyPanel.SkillPath.NodeProgress,
        user_id: user.id,
        node_id: "arda-l1-taban"
      )

    assert row.reminder_interval_days == 2

    assert {:ok, _} = SkillPath.mark_move_done(user.id, "arda-l1-taban")
    assert SkillPath.reminder_queue(user.id) == []
    refute SkillPath.due_futbol_reminder(user.id)
  end

  test "optional #Futbol note is saved on the home notes list" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)
    {:ok, _} = SkillPath.choose_idol_path(user.id, "arda_guler")

    assert {:ok, payload} =
             SkillPath.mark_move_done(user.id, "arda-l1-taban", %{
               "note" => "Sol ayakla 7 tane üst üste yaptım",
               "save_note" => "true"
             })

    assert payload.note
    assert payload.note.tags =~ "Futbol"
    refute SkillPath.home_hidden_note?(payload.note)
    listed = Hub.list(user.id, "note", "Futbol", "")
    assert Enum.any?(listed, &(&1.id == payload.note.id))

    assert {:ok, skipped} =
             SkillPath.mark_move_struggle(user.id, "arda-l1-taban", %{
               "note" => "kaydetme",
               "save_note" => "false"
             })

    refute skipped.note
  end

  test "weak foot check-in is once per day and stays encouraging" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)

    assert {:ok, first} = SkillPath.weak_foot_checkin(user.id)
    refute first.already?
    assert first.message == "Kaldığın yerden devam!"

    assert {:ok, second} = SkillPath.weak_foot_checkin(user.id)
    assert second.already?
    assert second.message == "Kaldığın yerden devam!"
  end

  test "due reminder banner stays hidden while the module is off" do
    user = user!()
    refute SkillPath.due_futbol_reminder(user.id)
  end

  test "fitness pack is playable with three environment paths and local covers" do
    fitness = Packs.get!("fitness")
    football = Packs.get!("football")

    assert fitness.playable?
    assert football.playable?
    assert Packs.progressive_reps?(fitness)
    refute Packs.progressive_reps?(football)

    assert Enum.map(Packs.idol_paths(fitness), & &1.id) == [
             "fitness_evde",
             "fitness_park",
             "fitness_salon"
           ]

    evde = Packs.idol_path(fitness, "fitness_evde")
    park = Packs.idol_path(fitness, "fitness_park")
    salon = Packs.idol_path(fitness, "fitness_salon")
    assert hd(evde.steps).move_id == "evde-sinav"
    assert hd(park.steps).move_id == "park-bank-sinav"
    assert hd(salon.steps).move_id == "salon-itis"

    priv = :code.priv_dir(:e_any_panel) |> to_string()

    for path <- [evde, park, salon] do
      cover =
        Path.join([priv, "static", "images", "gelisim", "fitness", "units", "#{path.id}.jpg"])

      assert File.regular?(cover), "missing fitness unit cover #{path.id}"

      refute File.regular?(
               Path.join([
                 priv,
                 "static",
                 "images",
                 "gelisim",
                 "fitness",
                 "units",
                 "#{path.id}.svg"
               ])
             )

      for step <- path.steps do
        move = Packs.move(fitness, step.move_id)
        assert move

        move_cover =
          Path.join([
            priv,
            "static",
            "images",
            "gelisim",
            "fitness",
            "moves",
            "#{step.move_id}.jpg"
          ])

        assert File.regular?(move_cover), "missing fitness move cover #{step.move_id}"

        refute File.regular?(
                 Path.join([
                   priv,
                   "static",
                   "images",
                   "gelisim",
                   "fitness",
                   "moves",
                   "#{step.move_id}.svg"
                 ])
               )

        assert is_binary(move.youtube_id) and move.youtube_id != "",
               "missing fitness youtube_id #{step.move_id}"
      end
    end
  end

  test "every fitness move has a local photo and a youtube tutorial id" do
    fitness = Packs.get!("fitness")
    priv = :code.priv_dir(:e_any_panel) |> to_string()

    assert length(fitness.moves) == 13

    for move <- fitness.moves do
      cover =
        Path.join([priv, "static", "images", "gelisim", "fitness", "moves", "#{move.id}.jpg"])

      assert File.regular?(cover), "missing fitness move photo #{move.id}"
      assert is_binary(move.youtube_id), "missing youtube_id for #{move.id}"
      assert String.match?(move.youtube_id, ~r/^[A-Za-z0-9_-]{11}$/)
    end

    for unit <- fitness.units do
      cover =
        Path.join([priv, "static", "images", "gelisim", "fitness", "units", "#{unit.id}.jpg"])

      assert File.regular?(cover), "missing fitness unit photo #{unit.id}"
    end
  end

  test "choosing fitness persists and keeps football progress intact" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)
    {:ok, _} = SkillPath.choose_idol_path(user.id, "arda_guler")
    assert SkillPath.today_task(user.id).step.id == "arda-l1-taban"

    assert {:ok, %{pack: pack, profile: profile}} = SkillPath.choose_pack(user.id, "fitness")
    assert pack.id == "fitness"
    assert profile.pack_id == "fitness"
    assert profile.active_idol_path == "fitness_evde"
    assert SkillPath.active_pack_id(user.id) == "fitness"

    task = SkillPath.today_task(user.id, "fitness")
    assert task.step.id == "evde-l1-sinav"
    assert task.target_label == "Bugünkü hedef: 1 şınav"
    assert task.current_reps == 1

    football_task = SkillPath.today_task(user.id, "football")
    assert football_task.step.id == "arda-l1-taban"

    assert {:ok, _} = SkillPath.choose_pack(user.id, "football")
    assert SkillPath.active_pack_id(user.id) == "football"
    assert SkillPath.today_task(user.id).step.id == "arda-l1-taban"
    assert {:error, :unknown_pack} = SkillPath.choose_pack(user.id, "chess")
  end

  test "fitness environments start at 1 rep and ramp after Yaptım" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.choose_pack(user.id, "fitness")

    evde = SkillPath.today_task(user.id, "fitness")
    assert evde.target_label == "Bugünkü hedef: 1 şınav"

    assert {:ok, first} = SkillPath.mark_move_done(user.id, "evde-l1-sinav", %{}, "fitness")
    assert first.stars == 1
    refute first.mastered?
    assert first.progress.target_reps == 2
    assert SkillPath.today_task(user.id, "fitness").target_label == "Bugünkü hedef: 2 şınav"

    assert {:ok, second} = SkillPath.mark_move_done(user.id, "evde-l1-sinav", %{}, "fitness")
    assert second.progress.target_reps == 3
    assert SkillPath.today_task(user.id, "fitness").current_reps == 3

    {:ok, _} = SkillPath.choose_idol_path(user.id, "fitness_park", "fitness")
    park = SkillPath.today_task(user.id, "fitness")
    assert park.step.id == "park-l1-bank-sinav"
    assert park.target_label == "Bugünkü hedef: 1 bank şınavı"

    {:ok, _} = SkillPath.choose_idol_path(user.id, "fitness_salon", "fitness")
    salon = SkillPath.today_task(user.id, "fitness")
    assert salon.step.id == "salon-l1-itis"
    assert salon.target_label == "Bugünkü hedef: 1 set · 1 tekrar hafif itiş"

    assert {:ok, salon_done} = SkillPath.mark_move_done(user.id, "salon-l1-itis", %{}, "fitness")
    assert salon_done.progress.target_reps == 2

    assert SkillPath.today_task(user.id, "fitness").target_label ==
             "Bugünkü hedef: 1 set · 2 tekrar hafif itiş"
  end

  test "fitness Zorlandım eases the target and queues a reminder" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.choose_pack(user.id, "fitness")
    {:ok, _} = SkillPath.mark_move_done(user.id, "evde-l1-sinav", %{}, "fitness")
    assert SkillPath.today_task(user.id, "fitness").current_reps == 2

    assert {:ok, payload} =
             SkillPath.mark_move_struggle(
               user.id,
               "evde-l1-sinav",
               %{
                 "reminder_interval_days" => "1"
               },
               "fitness"
             )

    assert payload.easier =~ "diz üstü"
    assert payload.progress.needs_practice
    assert payload.progress.target_reps == 1
    assert payload.progress.struggle_count == 1
    assert SkillPath.today_task(user.id, "fitness").current_reps == 1

    queue = SkillPath.reminder_queue(user.id, "fitness")
    assert length(queue) == 1
    assert hd(queue).node_id == "evde-l1-sinav"
    refute hd(queue).due?

    past = DateTime.utc_now() |> DateTime.add(-60, :second) |> DateTime.truncate(:second)

    payload.progress
    |> Ecto.Changeset.change(%{next_reminder_at: past})
    |> EAnyPanel.Repo.update!()

    banner = SkillPath.due_futbol_reminder(user.id)
    assert banner.pack_label == "Fitness"
    assert banner.title =~ "şınav"
    assert SkillPath.today_task(user.id, "fitness").due?

    assert {:ok, _} = SkillPath.mark_move_done(user.id, "evde-l1-sinav", %{}, "fitness")
    assert SkillPath.reminder_queue(user.id, "fitness") == []
  end

  test "optional #Fitness note is saved on the home notes list" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.choose_pack(user.id, "fitness")

    assert {:ok, payload} =
             SkillPath.mark_move_done(
               user.id,
               "evde-l1-sinav",
               %{"note" => "1 şınav yaptım", "save_note" => "true"},
               "fitness"
             )

    assert payload.note
    assert payload.note.tags =~ "Fitness"
    refute SkillPath.home_hidden_note?(payload.note)
    listed = Hub.list(user.id, "note", "Fitness", "")
    assert Enum.any?(listed, &(&1.id == payload.note.id))

    assert {:ok, skipped} =
             SkillPath.mark_move_struggle(
               user.id,
               "evde-l1-sinav",
               %{"note" => "kaydetme", "save_note" => "false"},
               "fitness"
             )

    refute skipped.note
  end

  test "nutrition catalogs are activity-agnostic and futbol is the first pack" do
    futbol = Nutrition.catalog("futbol")
    football_alias = Nutrition.catalog("football")
    fitness = Nutrition.catalog("fitness")
    satranc = Nutrition.catalog("satranc")

    assert futbol.activity_slug == "futbol"
    assert football_alias.activity_slug == "futbol"
    assert fitness.activity_slug == "fitness"
    assert satranc.activity_slug == "satranc"
    assert Nutrition.catalog("chess").activity_slug == "satranc"

    assert Enum.map(futbol.categories, & &1.id) == [
             "antrenman-oncesi",
             "antrenman-sonrasi",
             "mac-gunu",
             "su-uyku",
             "dikkat"
           ]

    assert Nutrition.safe_copy?()
    blob = inspect({futbol, fitness, satranc})
    refute blob =~ ~r/kalori|diyet|supplement|protein tozu/i

    user = user!()
    {:error, :capability_disabled} = SkillPath.toggle_nutrition(user.id, "water")

    user = enable!(user)
    {:ok, _} = SkillPath.ensure_profile(user.id)
    snap = SkillPath.nutrition_snapshot(user.id, "futbol")
    assert snap.available?
    assert snap.activity_slug == "futbol"
    assert snap.path_id == "genel"
    assert snap.today.done_count == 0
    assert length(snap.daily_items) == 3
    assert snap.idol_tip.body =~ "büyüme"

    {:ok, _} = SkillPath.choose_idol_path(user.id, "arda_guler")
    assert SkillPath.nutrition_snapshot(user.id, "futbol").idol_tip.body =~ "Çeviklik"
    {:ok, _} = SkillPath.choose_idol_path(user.id, "cristiano_ronaldo")
    assert SkillPath.nutrition_snapshot(user.id, "futbol").idol_tip.body =~ "zıplama"

    assert {:ok, first} = SkillPath.toggle_nutrition(user.id, "water", "futbol")
    assert first.snapshot.today.done_count == 1
    assert Enum.find(first.snapshot.daily_items, &(&1.id == "water")).done?

    assert {:ok, _} = SkillPath.toggle_nutrition(user.id, "produce", "futbol")
    assert {:ok, meal} = SkillPath.toggle_nutrition(user.id, "meal", "futbol")
    assert meal.snapshot.today.complete?
    assert meal.snapshot.today.message =~ "Süper"

    assert {:ok, undone} = SkillPath.toggle_nutrition(user.id, "meal", "futbol")
    refute undone.snapshot.today.complete?
    assert {:error, :unknown_item} = SkillPath.toggle_nutrition(user.id, "dessert", "futbol")
    assert {:error, :unknown_activity} = SkillPath.toggle_nutrition(user.id, "water", "yoga")

    {:ok, _} = SkillPath.choose_pack(user.id, "fitness")
    fitness_snap = SkillPath.nutrition_snapshot(user.id)
    assert fitness_snap.activity_slug == "fitness"
    assert {:ok, fitness_check} = SkillPath.toggle_nutrition(user.id, "water")
    assert fitness_check.snapshot.activity_slug == "fitness"
    assert SkillPath.nutrition_snapshot(user.id, "futbol").today.done_count == 2
  end

  test "nutrition check writes a short #Futbol note without hiding it" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)
    {:ok, _} = SkillPath.toggle_nutrition(user.id, "water")
    {:ok, _} = SkillPath.toggle_nutrition(user.id, "produce")

    assert {:ok, payload} =
             SkillPath.save_nutrition_note(user.id, %{"note" => "Suyumu içtim"}, "futbol")

    assert payload.note.tags =~ "Futbol"
    assert payload.note.body =~ "Suyumu içtim"
    assert payload.note.body =~ "Meyve / sebze yedim"
    refute payload.note.body =~ "Suyumu içtim\nSuyumu içtim"
    refute SkillPath.home_hidden_note?(payload.note)
    listed = Hub.list(user.id, "note", "Futbol", "")
    assert Enum.any?(listed, &(&1.id == payload.note.id))

    {:ok, _} = SkillPath.toggle_nutrition(user.id, "meal")
    assert {:ok, again} = SkillPath.save_nutrition_note(user.id, %{})
    assert again.note.id == payload.note.id
    assert again.note.body =~ "Antrenman öğünüm tamamdı"
  end

  defp mp4_bytes do
    <<0, 0, 0, 24, "ftyp", "isom", 0, 0, 0, 0, "isom", "mp41">>
  end
end
