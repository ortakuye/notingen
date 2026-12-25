defmodule EAnyPanel.SkillPathTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, Hub, SkillPath}
  alias EAnyPanel.SkillPath.{Generator, Packs}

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
               "video_url" => "https://example.test/trivela.mp4",
               "bytes" => "fake-bytes",
               "filename" => "trivela.mp4"
             })

    assert attempt.status == "pending"
    refute SkillPath.can_view_attempt?(user!().id, attempt)
    assert SkillPath.can_view_attempt?(coach.id, attempt)

    assert {:ok, reviewed} = SkillPath.review_attempt(coach.id, attempt.id, "passed")
    assert reviewed.status == "passed"

    path = SkillPath.path(athlete.id)
    node = path |> Enum.flat_map(& &1.nodes) |> Enum.find(&(&1.id == "trivela"))
    assert node.badge == "bronze"
    assert node.state == "mastered"

    {:ok, attempt2} =
      SkillPath.submit_attempt(athlete.id, "trivela", %{
        "video_url" => "https://example.test/2.mp4"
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
end
