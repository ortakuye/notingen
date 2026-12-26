defmodule EAnyPanel.SkillPath do
  @moduledoc """
  Domain-agnostic Gelişim Yolu engine.

  Packs define profile fields, environments, skill axes, idols and lesson cards.
  User actions stay note-simple: a one-line log, a photo, a short video, or a tap
  on a saved move note. Master data and motion are mirrored as private hub notes.
  """

  import Ecto.Query
  alias EAnyPanel.{Accounts, Capabilities, LocalTime, Messaging, Repo}

  alias EAnyPanel.SkillPath.{
    Attempt,
    Daily,
    Generator,
    League,
    Log,
    Media,
    MetricSample,
    MoveMedia,
    NodeProgress,
    Notes,
    Nutrition,
    Packs,
    Profile,
    Settings
  }

  @capability "skill_path"
  @base_rating 42

  def capability_id, do: @capability

  def enabled?(user_id), do: Capabilities.enabled?(user_id, @capability)

  def require_enabled(user_id), do: Capabilities.require_enabled(user_id, @capability)

  def playable_packs, do: Packs.playable()
  def pack(id \\ Packs.default_id()), do: Packs.get!(id)

  def active_pack_id(user_id) do
    case Repo.get_by(Settings, user_id: user_id) do
      %Settings{active_pack_id: id} when is_binary(id) ->
        pack = Packs.get(id)
        if pack && pack.playable?, do: id, else: Packs.default_id()

      _ ->
        Packs.default_id()
    end
  end

  def active_pack(user_id), do: Packs.get!(active_pack_id(user_id))

  def choose_pack(user_id, pack_id) when is_binary(pack_id) do
    pack = Packs.get(pack_id)

    with :ok <- require_enabled(user_id),
         %{playable?: true} <- pack || {:error, :unknown_pack} do
      settings =
        case Repo.get_by(Settings, user_id: user_id) do
          nil -> %Settings{user_id: user_id}
          existing -> existing
        end

      {:ok, _} =
        settings
        |> Settings.changeset(%{active_pack_id: pack.id})
        |> Repo.insert_or_update()

      {:ok, profile} = ensure_profile(user_id, pack.id)
      {:ok, %{pack: pack, profile: profile}}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :unknown_pack}
    end
  end

  def home_hidden_note?(entry), do: Notes.hidden_from_home?(entry)

  def ensure_profile(user_id, pack_id \\ Packs.default_id()) do
    pack = Packs.get!(pack_id)

    case Repo.get_by(Profile, user_id: user_id, pack_id: pack_id) do
      %Profile{} = profile ->
        {:ok, maybe_seed_notes(user_id, pack, profile)}

      nil ->
        ratings = Map.new(pack.skill_axes, &{&1.id, @base_rating})

        {:ok, profile} =
          %Profile{user_id: user_id}
          |> Profile.changeset(%{
            pack_id: pack_id,
            fields: %{},
            skill_ratings: ratings,
            active_idol_path: Packs.default_path_id(pack)
          })
          |> Repo.insert()

        {:ok, maybe_seed_notes(user_id, pack, profile)}
    end
  end

  def get_profile(user_id, pack_id \\ Packs.default_id()) do
    Repo.get_by(Profile, user_id: user_id, pack_id: pack_id)
  end

  def save_profile(user_id, attrs, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id),
         {:ok, profile} <- ensure_profile(user_id, pack_id) do
      pack = Packs.get!(pack_id)
      fields = normalize_fields(pack, attrs, profile.fields || %{})
      history_changed? = history_changed?(pack, profile.fields || %{}, fields)

      {:ok, profile} =
        profile
        |> Profile.changeset(%{fields: fields})
        |> Repo.update()

      if history_changed? or profile_history_empty?(profile.id) do
        append_history(profile, pack, fields)
      end

      {:ok, sync_profile_note(user_id, pack, profile)}
    end
  end

  def choose_idol(user_id, idol_id, pack_id \\ Packs.default_id()) do
    pack = Packs.get!(pack_id)

    with :ok <- require_enabled(user_id),
         %{} <- Packs.idol(pack, idol_id) || {:error, :unknown_idol},
         {:ok, profile} <- ensure_profile(user_id, pack_id) do
      {:ok, profile} =
        profile
        |> Profile.changeset(%{idol_id: idol_id})
        |> Repo.update()

      {:ok, sync_profile_note(user_id, pack, profile)}
    else
      {:error, reason} -> {:error, reason}
      nil -> {:error, :unknown_idol}
    end
  end

  def set_reviewer(user_id, reviewer_id, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id),
         {:ok, profile} <- ensure_profile(user_id, pack_id) do
      reviewer_id = parse_int(reviewer_id)

      profile
      |> Profile.changeset(%{reviewer_user_id: reviewer_id})
      |> Repo.update()
    end
  end

  def history(user_id, pack_id \\ Packs.default_id()) do
    case get_profile(user_id, pack_id) do
      nil ->
        []

      profile ->
        Repo.all(
          from s in MetricSample,
            where: s.profile_id == ^profile.id,
            order_by: [asc: s.recorded_at, asc: s.id]
        )
    end
  end

  def path(user_id, pack_id \\ Packs.default_id()) do
    pack = Packs.get!(pack_id)
    progress = progress_map(user_id, pack_id)

    case Daily.path_units(user_id, pack_id, progress, &current_node_id/2, &node_state/4) do
      :curriculum ->
        node_ids = Packs.node_ids(pack)
        current_id = current_node_id(node_ids, progress)

        Enum.map(pack.units, fn unit ->
          nodes =
            Enum.map(unit.node_ids, fn node_id ->
              move = Packs.move(pack, node_id)
              row = Map.get(progress, node_id)
              state = node_state(node_id, node_ids, progress, current_id)

              %{
                id: node_id,
                title: (move && move.title) || node_id,
                move: move,
                move_id: node_id,
                state: state,
                badge: (row && row.badge) || "none",
                practice_count: (row && row.practice_count) || 0,
                best_score: (row && row.best_score) || 0,
                mastery_stars: (row && row.mastery_stars) || 0,
                needs_practice: row && row.needs_practice,
                note_id: move_note_id(user_id, pack_id, node_id)
              }
            end)

          Map.put(unit, :nodes, nodes)
        end)

      units ->
        units
    end
  end

  def choose_idol_path(user_id, path_id, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id) do
      Daily.choose_path(user_id, path_id, pack_id)
    end
  end

  def today_task(user_id, pack_id \\ Packs.default_id()), do: Daily.today_task(user_id, pack_id)

  def reminder_queue(user_id, pack_id \\ Packs.default_id()),
    do: Daily.reminder_queue(user_id, pack_id)

  def due_futbol_reminder(user_id), do: Daily.due_banner(user_id)
  def due_reminder(user_id), do: Daily.due_banner(user_id)

  def mark_move_done(user_id, node_id, attrs \\ %{}, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id) do
      Daily.mark_done(user_id, node_id, attrs, pack_id)
    end
  end

  def mark_move_struggle(user_id, node_id, attrs \\ %{}, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id) do
      Daily.mark_struggle(user_id, node_id, attrs, pack_id)
    end
  end

  def advance_move(user_id, node_id, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id) do
      Daily.advance(user_id, node_id, pack_id)
    end
  end

  def set_reminder_days(user_id, node_id, days, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id) do
      Daily.set_reminder_days(user_id, node_id, days, pack_id)
    end
  end

  def weak_foot_checkin(user_id, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id) do
      Daily.weak_foot_checkin(user_id, pack_id)
    end
  end

  def nutrition_snapshot(user_id, activity \\ nil), do: Nutrition.snapshot(user_id, activity)

  def toggle_nutrition(user_id, item_id, activity \\ nil) do
    Nutrition.toggle(user_id, item_id, activity)
  end

  def save_nutrition_note(user_id, attrs \\ %{}, activity \\ nil) do
    Nutrition.save_note(user_id, attrs, activity)
  end

  def nutrition_available?(pack_or_slug), do: Nutrition.available?(pack_or_slug)

  def idol_paths(pack_id \\ Packs.default_id()), do: Packs.idol_paths(Packs.get!(pack_id))

  def generate_session(user_id, opts, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id),
         {:ok, profile} <- ensure_profile(user_id, pack_id) do
      pack = Packs.get!(pack_id)
      age = age_from_fields(profile.fields || %{})
      recent = recent_axes(user_id, pack_id)

      session =
        Generator.generate(pack,
          environment: opts[:environment] || opts["environment"],
          duration: opts[:duration] || opts["duration"],
          age: age,
          idol_id: profile.idol_id,
          recent_axes: recent
        )

      {:ok, session}
    end
  end

  def complete_session(user_id, session, pack_id \\ Packs.default_id()) when is_map(session) do
    duration = session[:duration] || session["duration"] || 15
    env = get_in(session, [:environment, :id]) || get_in(session, ["environment", "id"]) || ""

    log_practice(
      user_id,
      %{
        "focus" => "antrenman",
        "duration_min" => duration,
        "energy" => 4,
        "note" => "Üretilen seans tamamlandı",
        "environment" => env,
        "source" => "session"
      },
      pack_id
    )
  end

  def log_practice(user_id, attrs, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id),
         {:ok, profile} <- ensure_profile(user_id, pack_id) do
      pack = Packs.get!(pack_id)
      attrs = stringify(attrs)
      duration = parse_int(attrs["duration_min"]) || 10
      energy = parse_int(attrs["energy"]) || 3
      focus = attrs["focus"] || "pas"
      source = attrs["source"] || "quick"
      move_id = blank_to_nil(attrs["move_id"])
      xp = xp_for_log(duration, energy, source)

      {:ok, note} =
        Notes.create_log_note(
          user_id,
          log_title(pack, focus, duration),
          log_body(pack, attrs, duration, energy)
        )

      {:ok, log} =
        %Log{user_id: user_id}
        |> Log.changeset(%{
          pack_id: pack_id,
          focus: focus,
          duration_min: duration,
          energy: energy,
          note: attrs["note"] || "",
          environment: attrs["environment"] || "",
          source: source,
          move_id: move_id,
          xp_awarded: xp,
          note_id: note.id
        })
        |> Repo.insert()

      maybe_attach_capture(user_id, log, attrs)

      {:ok, profile} = bump_progress(profile, pack, xp, focus, move_id, duration)
      {:ok, %{log: log, profile: profile, note: note}}
    end
  end

  def save_move_media(user_id, move_id, youtube_url, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id) do
      row =
        case Repo.get_by(MoveMedia, user_id: user_id, pack_id: pack_id, move_id: move_id) do
          nil -> %MoveMedia{user_id: user_id}
          existing -> existing
        end

      row
      |> MoveMedia.changeset(%{
        pack_id: pack_id,
        move_id: move_id,
        youtube_url: youtube_url || ""
      })
      |> Repo.insert_or_update()
    end
  end

  def move_media(user_id, move_id, pack_id \\ Packs.default_id()) do
    Repo.get_by(MoveMedia, user_id: user_id, pack_id: pack_id, move_id: move_id)
  end

  def submit_attempt(user_id, move_id, attrs, pack_id \\ Packs.default_id()) do
    with :ok <- require_enabled(user_id),
         {:ok, profile} <- ensure_profile(user_id, pack_id) do
      pack = Packs.get!(pack_id)
      move = Packs.move(pack, move_id) || %{title: move_id, id: move_id}
      attrs = stringify(attrs)

      {:ok, note} =
        Notes.upsert(
          user_id,
          nil,
          "Deneme · #{move.title}",
          "Kısa video / foto denemesi. İnceleme bekliyor.\nHareket: #{move.title}",
          ["gelisim-deneme"]
        )

      {:ok, attempt} =
        %Attempt{user_id: user_id}
        |> Attempt.changeset(%{
          pack_id: pack_id,
          move_id: move_id,
          video_url: blank_to_nil(attrs["video_url"]),
          status: "pending",
          reviewer_user_id: profile.reviewer_user_id || user_id,
          note_id: note.id
        })
        |> Repo.insert()

      attempt = store_attempt_bytes(user_id, attempt, attrs)
      attempt = notify_reviewer(user_id, profile, attempt, move)
      {:ok, attempt}
    end
  end

  def review_attempt(actor_id, attempt_id, decision) when decision in ~w(passed retry) do
    attempt = Repo.get(Attempt, attempt_id)

    cond do
      is_nil(attempt) ->
        {:error, :not_found}

      not can_review?(actor_id, attempt) ->
        {:error, :forbidden}

      attempt.status != "pending" ->
        {:error, :already_reviewed}

      true ->
        feedback = if decision == "passed", do: "Başardı", else: "Biraz daha pratik"

        {:ok, attempt} =
          attempt
          |> Attempt.changeset(%{status: decision, feedback: feedback})
          |> Repo.update()

        if decision == "passed" do
          award_mastery(attempt)
        end

        {:ok, attempt}
    end
  end

  def pending_reviews(user_id) do
    Repo.all(
      from a in Attempt,
        where:
          a.status == "pending" and (a.reviewer_user_id == ^user_id or a.user_id == ^user_id),
        order_by: [desc: a.id]
    )
  end

  def get_attempt(id), do: Repo.get(Attempt, id)

  def can_view_attempt?(user_id, %Attempt{} = attempt) do
    user_id == attempt.user_id or user_id == attempt.reviewer_user_id
  end

  def can_view_attempt?(_, _), do: false

  def league(pack_id \\ Packs.default_id()), do: League.standings(pack_id)

  def weekly_challenge(pack_id \\ Packs.default_id()) do
    pack = Packs.get!(pack_id)
    ids = pack.weekly_challenge_ids || Enum.map(pack.moves, & &1.id)
    week = Date.utc_today() |> Date.beginning_of_week() |> Date.to_iso8601()
    idx = :erlang.phash2(week, length(ids))
    move_id = Enum.at(ids, idx)
    Packs.move(pack, move_id)
  end

  def player_card(user_id, pack_id \\ Packs.default_id()) do
    pack = Packs.get!(pack_id)
    profile = get_profile(user_id, pack_id)

    ratings =
      (profile && profile.skill_ratings) || Map.new(pack.skill_axes, &{&1.id, @base_rating})

    idol = profile && profile.idol_id && Packs.idol(pack, profile.idol_id)

    %{
      pack: pack,
      profile: profile,
      ratings: ratings,
      idol: idol,
      proximity: proximity(ratings, idol),
      level: level_for((profile && profile.xp) || 0),
      xp: (profile && profile.xp) || 0,
      streak: (profile && profile.streak) || 0
    }
  end

  def list_logs(user_id, pack_id \\ Packs.default_id(), limit \\ 12) do
    Repo.all(
      from l in Log,
        where: l.user_id == ^user_id and l.pack_id == ^pack_id,
        order_by: [desc: l.id],
        limit: ^limit
    )
  end

  def youtube_embed(url_or_id) when is_binary(url_or_id) do
    cond do
      String.match?(url_or_id, ~r/^[A-Za-z0-9_-]{11}$/) ->
        url_or_id

      true ->
        case Regex.run(~r/(?:v=|youtu\.be\/|embed\/|shorts\/)([A-Za-z0-9_-]{11})/, url_or_id) do
          [_, id] -> id
          _ -> nil
        end
    end
  end

  def youtube_embed(_), do: nil

  def youtube_watch(move, custom_url) do
    cond do
      is_binary(custom_url) and custom_url != "" ->
        custom_url

      is_binary(move.youtube_id) ->
        "https://www.youtube.com/watch?v=#{move.youtube_id}"

      true ->
        "https://www.youtube.com/results?search_query=#{URI.encode(move.youtube_query || move.title)}"
    end
  end

  defp maybe_seed_notes(user_id, pack, profile) do
    unless pack_notes_seeded?(user_id, pack.id) do
      seed_pack_notes(user_id, pack)
    end

    sync_profile_note(user_id, pack, profile)
  end

  defp pack_notes_seeded?(user_id, pack_id) do
    Repo.exists?(
      from e in EAnyPanel.HubEntry,
        where:
          e.user_id == ^user_id and e.category == "gelisim" and
            ilike(e.tags, ^"%gelisim-pack-#{pack_id}%")
    )
  end

  defp seed_pack_notes(user_id, pack) do
    {:ok, _} =
      Notes.upsert(
        user_id,
        nil,
        "Paket · #{pack.label}",
        pack_note_body(pack),
        ["gelisim-pack-#{pack.id}"]
      )

    Enum.each(pack.idols, fn idol ->
      {:ok, _} =
        Notes.upsert(
          user_id,
          nil,
          "İdol · #{idol.name}",
          idol_note_body(pack, idol),
          ["gelisim-idol", "gelisim-idol-#{idol.id}"]
        )
    end)

    Enum.each(pack.moves, fn move ->
      {:ok, _} =
        Notes.upsert(
          user_id,
          nil,
          "Hareket · #{move.title}",
          move_note_body(pack, move),
          ["gelisim-hareket", "gelisim-hareket-#{move.id}"]
        )
    end)
  end

  defp sync_profile_note(user_id, pack, profile) do
    body = profile_note_body(pack, profile, history(user_id, pack.id))

    {:ok, note} =
      Notes.upsert(user_id, profile.note_id, "Profil · #{pack.label}", body, ["gelisim-profil"])

    if profile.note_id == note.id do
      profile
    else
      {:ok, updated} = profile |> Profile.changeset(%{note_id: note.id}) |> Repo.update()
      updated
    end
  end

  defp move_note_id(user_id, _pack_id, move_id) do
    tag = "gelisim-hareket-#{move_id}"

    Repo.one(
      from e in EAnyPanel.HubEntry,
        where: e.user_id == ^user_id and ilike(e.tags, ^"%#{tag}%"),
        select: e.id,
        limit: 1
    )
  end

  defp normalize_fields(pack, attrs, existing) do
    attrs = stringify(attrs)

    fields =
      Enum.reduce(pack.profile_fields, existing, fn field, acc ->
        key = field.id

        if Map.has_key?(attrs, key) do
          Map.put(acc, key, coerce_field(field, attrs[key]))
        else
          acc
        end
      end)

    club = parse_number(fields["weekly_hours_club"]) || 0
    individual = parse_number(fields["weekly_hours_individual"]) || 0

    if club > 0 or individual > 0 do
      Map.put(fields, "weekly_hours", club + individual)
    else
      fields
    end
  end

  defp coerce_field(%{type: "number"}, value), do: parse_number(value)
  defp coerce_field(_, value), do: value |> to_string() |> String.trim()

  defp history_changed?(pack, old, new) do
    Enum.any?(pack.history_fields, fn key ->
      Map.get(old, key) != Map.get(new, key) and not is_nil(Map.get(new, key))
    end)
  end

  defp profile_history_empty?(profile_id) do
    not Repo.exists?(from s in MetricSample, where: s.profile_id == ^profile_id)
  end

  defp append_history(profile, pack, fields) do
    metrics = Map.take(fields, pack.history_fields)

    %MetricSample{}
    |> MetricSample.changeset(%{
      profile_id: profile.id,
      recorded_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: metrics
    })
    |> Repo.insert()
  end

  defp bump_progress(profile, pack, xp, focus, move_id, duration) do
    today = LocalTime.today()
    streak = next_streak(profile, today)
    ratings = bump_ratings(pack, profile.skill_ratings || %{}, focus, move_id)

    {:ok, profile} =
      profile
      |> Profile.changeset(%{
        xp: (profile.xp || 0) + xp,
        streak: streak,
        last_trained_on: today,
        skill_ratings: ratings
      })
      |> Repo.update()

    if is_binary(move_id), do: touch_node(profile.user_id, pack.id, move_id, duration)
    {:ok, profile}
  end

  defp next_streak(profile, today) do
    cond do
      profile.last_trained_on == today -> max(profile.streak || 1, 1)
      profile.last_trained_on == Date.add(today, -1) -> (profile.streak || 0) + 1
      true -> 1
    end
  end

  defp bump_ratings(pack, ratings, focus, move_id) do
    axis =
      cond do
        is_binary(move_id) ->
          move = Packs.move(pack, move_id)
          move && move.axis

        true ->
          area = Enum.find(pack.focus_areas, &(&1.id == focus))
          area && area.axis
      end

    if is_binary(axis) do
      current = Map.get(ratings, axis, @base_rating)
      Map.put(ratings, axis, min(current + 1, 99))
    else
      ratings
    end
  end

  defp touch_node(user_id, pack_id, node_id, score) do
    row =
      case Repo.get_by(NodeProgress, user_id: user_id, pack_id: pack_id, node_id: node_id) do
        nil -> %NodeProgress{user_id: user_id}
        existing -> existing
      end

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    row
    |> NodeProgress.changeset(%{
      pack_id: pack_id,
      node_id: node_id,
      status: "done",
      practice_count: (row.practice_count || 0) + 1,
      best_score: max(row.best_score || 0, score || 0),
      completed_at: row.completed_at || now
    })
    |> Repo.insert_or_update()
  end

  defp award_mastery(attempt) do
    row =
      case Repo.get_by(NodeProgress,
             user_id: attempt.user_id,
             pack_id: attempt.pack_id,
             node_id: attempt.move_id
           ) do
        nil -> %NodeProgress{user_id: attempt.user_id}
        existing -> existing
      end

    badge = next_badge(row.badge || "none")
    bonus = %{"bronze" => 40, "silver" => 70, "gold" => 100}[badge] || 40
    pack = Packs.get!(attempt.pack_id)
    profile = get_profile(attempt.user_id, attempt.pack_id)

    row
    |> NodeProgress.changeset(%{
      pack_id: attempt.pack_id,
      node_id: attempt.move_id,
      status: "done",
      badge: badge,
      practice_count: (row.practice_count || 0) + 1,
      completed_at: row.completed_at || DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.insert_or_update()

    if profile do
      {:ok, _} = bump_progress(profile, pack, bonus, "mac", attempt.move_id, bonus)
    end

    :ok
  end

  defp next_badge("none"), do: "bronze"
  defp next_badge("bronze"), do: "silver"
  defp next_badge("silver"), do: "gold"
  defp next_badge("gold"), do: "gold"
  defp next_badge(_), do: "bronze"

  defp progress_map(user_id, pack_id) do
    Repo.all(from p in NodeProgress, where: p.user_id == ^user_id and p.pack_id == ^pack_id)
    |> Map.new(&{&1.node_id, &1})
  end

  defp current_node_id(node_ids, progress) do
    Enum.find(node_ids, fn id ->
      row = Map.get(progress, id)
      is_nil(row) or row.status != "done"
    end) || List.last(node_ids)
  end

  defp node_state(node_id, node_ids, progress, current_id) do
    row = Map.get(progress, node_id)

    cond do
      row && row.badge not in [nil, "none"] -> "mastered"
      row && row.status == "done" -> "completed"
      node_id == current_id -> "current"
      locked?(node_id, node_ids, progress) -> "locked"
      true -> "upcoming"
    end
  end

  defp locked?(node_id, node_ids, progress) do
    idx = Enum.find_index(node_ids, &(&1 == node_id)) || 0

    if idx == 0 do
      false
    else
      prev = Enum.at(node_ids, idx - 1)
      row = Map.get(progress, prev)
      is_nil(row) or row.status != "done"
    end
  end

  defp recent_axes(user_id, pack_id) do
    list_logs(user_id, pack_id, 5)
    |> Enum.map(& &1.focus)
  end

  defp notify_reviewer(user_id, _profile, attempt, move) do
    reviewer_id = attempt.reviewer_user_id || user_id

    if reviewer_id != user_id do
      case Messaging.ensure_direct(user_id, reviewer_id) do
        {:ok, conv} ->
          case Messaging.send_card_message(user_id, conv.id, %{
                 body: "Hareket denemesi: #{move.title}. İnceleme bekliyor.",
                 attachment_type: "skill_path_attempt",
                 attachment_id: attempt.id
               }) do
            {:ok, msg, _} ->
              {:ok, attempt} =
                attempt
                |> Attempt.changeset(%{message_id: msg.id, conversation_id: conv.id})
                |> Repo.update()

              attempt

            {:ok, msg} ->
              {:ok, attempt} =
                attempt
                |> Attempt.changeset(%{message_id: msg.id, conversation_id: conv.id})
                |> Repo.update()

              attempt

            _ ->
              attempt
          end

        _ ->
          attempt
      end
    else
      attempt
    end
  end

  defp can_review?(actor_id, attempt) do
    actor_id == attempt.reviewer_user_id or actor_id == attempt.user_id
  end

  defp store_attempt_bytes(user_id, attempt, attrs) do
    bytes = attrs["bytes"]
    filename = attrs["filename"] || "attempt.mp4"

    if is_binary(bytes) and bytes != "" do
      {:ok, rel} = Media.store(user_id, attempt.id, filename, bytes)

      {:ok, attempt} =
        attempt
        |> Attempt.changeset(%{video_relpath: rel})
        |> Repo.update()

      attempt
    else
      attempt
    end
  end

  defp maybe_attach_capture(user_id, log, attrs) do
    bytes = attrs["bytes"]
    filename = attrs["filename"]

    if is_binary(bytes) and bytes != "" and is_integer(log.note_id) do
      {:ok, rel} = Media.store(user_id, "log-#{log.id}", filename || "capture.jpg", bytes)

      Notes.upsert(
        user_id,
        log.note_id,
        log_title(Packs.get!(log.pack_id), log.focus, log.duration_min),
        log_body(Packs.get!(log.pack_id), attrs, log.duration_min, log.energy) <>
          "\n\nEk: #{rel}",
        ["gelisim-kayit"]
      )
    end

    :ok
  end

  defp xp_for_log(duration, energy, source) do
    base = duration * 2 + energy
    if source == "session", do: base + 10, else: base
  end

  defp level_for(xp), do: div(xp, 100) + 1

  defp proximity(_ratings, nil), do: 0

  defp proximity(ratings, idol) do
    axes = Map.keys(idol.ratings)

    if axes == [] do
      0
    else
      avg =
        axes
        |> Enum.map(fn axis ->
          mine = Map.get(ratings, axis, @base_rating)
          theirs = Map.get(idol.ratings, axis, 1)
          min(mine / max(theirs, 1), 1.0)
        end)
        |> Enum.sum()
        |> Kernel./(length(axes))

      round(avg * 100)
    end
  end

  defp age_from_fields(fields) do
    year = parse_int(fields["birth_year"])
    if year, do: LocalTime.today().year - year, else: nil
  end

  defp log_title(pack, focus, duration), do: "#{pack.label} · #{focus} · #{duration} dk"

  defp log_body(pack, attrs, duration, energy) do
    """
    #{pack.label} antrenman notu
    Odak: #{attrs["focus"] || "pas"}
    Süre: #{duration} dk
    Enerji: #{energy}/5
    Ortam: #{attrs["environment"] || "-"}
    #{attrs["note"] || ""}
    """
    |> String.trim()
  end

  defp pack_note_body(pack) do
    axes = Enum.map_join(pack.skill_axes, ", ", & &1.label)

    "Paket: #{pack.label}\nEksenler: #{axes}\nOrtamlar: #{Enum.map_join(pack.environments, ", ", & &1.label)}"
  end

  defp idol_note_body(pack, idol) do
    ratings =
      Enum.map_join(pack.skill_axes, "\n", fn axis ->
        "#{axis.label}: #{Map.get(idol.ratings, axis.id)}"
      end)

    "#{idol.name}\n#{idol.role}\n#{ratings}"
  end

  defp move_note_body(_pack, move) do
    steps = move.steps |> Enum.with_index(1) |> Enum.map_join("\n", fn {s, i} -> "#{i}. #{s}" end)

    """
    #{move.title}
    Hedef: #{move.target}
    #{steps}
    İpucu: #{move.tip}
    Video: #{youtube_watch(move, nil)}
    """
    |> String.trim()
  end

  defp profile_note_body(pack, profile, samples) do
    fields = profile.fields || %{}

    lines =
      Enum.map(pack.profile_fields, fn field ->
        "#{field.label}: #{Map.get(fields, field.id) || "-"}"
      end)

    history =
      samples
      |> Enum.map(fn s ->
        stamp = LocalTime.format(s.recorded_at)
        metrics = Enum.map_join(s.metrics || %{}, ", ", fn {k, v} -> "#{k}=#{v}" end)
        "#{stamp} · #{metrics}"
      end)
      |> Enum.join("\n")

    """
    #{pack.label} profili
    İdol: #{profile.idol_id || "-"}
    XP: #{profile.xp} · Seri: #{profile.streak}
    #{Enum.join(lines, "\n")}

    Geçmiş:
    #{history}
    """
    |> String.trim()
  end

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp parse_int(v) when is_integer(v), do: v

  defp parse_int(v) when is_binary(v) do
    case Integer.parse(String.trim(v)) do
      {n, _} -> n
      :error -> nil
    end
  end

  defp parse_int(_), do: nil

  defp parse_number(v) when is_integer(v), do: v
  defp parse_number(v) when is_float(v), do: v

  defp parse_number(v) when is_binary(v) do
    case Float.parse(String.trim(v)) do
      {n, _} -> if n == trunc(n), do: trunc(n), else: n
      :error -> nil
    end
  end

  defp parse_number(_), do: nil

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v), do: v

  def reviewer_choices(user_id) do
    Accounts.list_users()
    |> Enum.reject(&(&1.id == user_id))
    |> Enum.take(20)
  end
end
