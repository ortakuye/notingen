defmodule EAnyPanel.SkillPath.Daily do
  @moduledoc """
  Kid-simple daily loop for Gelişim Yolu: idol path, 5-minute hero task,
  stars, struggle reminders, weak-foot check-in, optional #Futbol note.
  """

  import Ecto.Query
  alias EAnyPanel.{Hub, LocalTime, Repo}
  alias EAnyPanel.SkillPath.{NodeProgress, Packs, Profile}

  @default_path "genel"
  @cadences [1, 2, 3]

  def default_path, do: @default_path
  def cadences, do: @cadences

  def active_path_id(%Profile{active_idol_path: id}) when is_binary(id) and id != "", do: id
  def active_path_id(_), do: @default_path

  def choose_path(user_id, path_id, pack_id) do
    pack = Packs.get!(pack_id)

    with %{} = path <- Packs.idol_path(pack, path_id) || {:error, :unknown_path},
         {:ok, profile} <- fetch_profile(user_id, pack_id) do
      attrs = %{active_idol_path: path.id}

      attrs =
        if is_binary(path.idol_id) do
          Map.put(attrs, :idol_id, path.idol_id)
        else
          attrs
        end

      profile
      |> Profile.changeset(attrs)
      |> Repo.update()
    else
      {:error, reason} -> {:error, reason}
      nil -> {:error, :unknown_path}
    end
  end

  def path_units(user_id, pack_id, progress, current_id_fun, node_state_fun) do
    pack = Packs.get!(pack_id)
    profile = Repo.get_by(Profile, user_id: user_id, pack_id: pack_id)
    path_id = active_path_id(profile)
    path = Packs.idol_path(pack, path_id) || Packs.idol_path(pack, @default_path)

    if curriculum?(path) do
      :curriculum
    else
      steps = Packs.path_steps(pack, path.id)
      node_ids = Enum.map(steps, & &1.id)
      current_id = current_id_fun.(node_ids, progress)

      nodes =
        Enum.map(steps, fn step ->
          move = Packs.move(pack, step.move_id)
          row = Map.get(progress, step.id)
          state = node_state_fun.(step.id, node_ids, progress, current_id)

          %{
            id: step.id,
            title: step.title,
            move: move,
            move_id: step.move_id,
            state: reminder_state(state, row),
            badge: (row && row.badge) || "none",
            practice_count: (row && row.practice_count) || 0,
            best_score: (row && row.best_score) || 0,
            mastery_stars: (row && row.mastery_stars) || 0,
            needs_practice: row && row.needs_practice,
            note_id: nil
          }
        end)

      [
        %{
          id: path.id,
          title: path.title,
          node_ids: node_ids,
          nodes: nodes
        }
      ]
    end
  end

  def today_task(user_id, pack_id) do
    pack = Packs.get!(pack_id)
    profile = Repo.get_by(Profile, user_id: user_id, pack_id: pack_id)
    path_id = active_path_id(profile)
    path = Packs.idol_path(pack, path_id) || Packs.idol_path(pack, @default_path)
    progress = progress_map(user_id, pack_id)
    due = List.first(due_reminders(user_id, pack_id))

    step =
      cond do
        due -> resolve_step(pack, path_id, due.node_id)
        true -> current_step(pack, path_id, progress)
      end

    row = step && Map.get(progress, step.id)
    stars = (row && row.mastery_stars) || 0

    %{
      path: path,
      path_id: path_id,
      step: step,
      move: step && Packs.move(pack, step.move_id),
      stars: stars,
      due?: not is_nil(due),
      needs_practice?: row && row.needs_practice,
      easier: step && step.easier,
      can_advance?: stars >= 1 and stars < 3 and not done?(row),
      mastered?: stars >= 3 or done?(row),
      nudge:
        if(due || (row && row.needs_practice),
          do: "Bu harekette biraz takılmıştık — bugün kolay adımla 3 dakika tekrar deneyelim!",
          else: nil
        )
    }
  end

  def reminder_queue(user_id, pack_id) do
    pack = Packs.get!(pack_id)
    profile = Repo.get_by(Profile, user_id: user_id, pack_id: pack_id)
    path_id = active_path_id(profile)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Repo.all(
      from p in NodeProgress,
        where: p.user_id == ^user_id and p.pack_id == ^pack_id and p.needs_practice == true,
        order_by: [asc: p.next_reminder_at, asc: p.id]
    )
    |> Enum.map(fn row ->
      step = resolve_step(pack, path_id, row.node_id)

      %{
        node_id: row.node_id,
        title: (step && step.title) || row.node_id,
        easier: (step && step.easier) || "Önce top dururken yavaşça 5 kez dene.",
        move_id: step && step.move_id,
        next_reminder_at: row.next_reminder_at,
        reminder_interval_days: row.reminder_interval_days || 1,
        struggle_count: row.struggle_count || 0,
        due?: due_row?(row, now),
        stars: row.mastery_stars || 0
      }
    end)
  end

  def due_reminders(user_id, pack_id) do
    reminder_queue(user_id, pack_id) |> Enum.filter(& &1.due?)
  end

  def due_banner(user_id, pack_id \\ Packs.default_id()) do
    if EAnyPanel.SkillPath.enabled?(user_id) do
      case List.first(due_reminders(user_id, pack_id)) do
        nil ->
          nil

        item ->
          %{
            title: item.title,
            easier: item.easier,
            href: "/admin/notingen/gelisim",
            node_id: item.node_id
          }
      end
    else
      nil
    end
  end

  def mark_done(user_id, node_id, attrs, pack_id) do
    attrs = stringify(attrs)

    with {:ok, profile} <- fetch_profile(user_id, pack_id),
         {:ok, step} <- fetch_step(profile, pack_id, node_id) do
      row = get_or_new(user_id, pack_id, node_id)
      stars = min((row.mastery_stars || 0) + 1, 3)
      mastered? = stars >= 3
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      {:ok, row} =
        row
        |> NodeProgress.changeset(%{
          pack_id: pack_id,
          node_id: node_id,
          status: if(mastered?, do: "done", else: row.status || "open"),
          practice_count: (row.practice_count || 0) + 1,
          mastery_stars: stars,
          needs_practice: false,
          next_reminder_at: nil,
          completed_at: if(mastered?, do: row.completed_at || now, else: row.completed_at)
        })
        |> Repo.insert_or_update()

      note = maybe_save_futbol_note(user_id, step, attrs)
      {:ok, %{progress: row, step: step, note: note, mastered?: mastered?, stars: stars}}
    end
  end

  def mark_struggle(user_id, node_id, attrs, pack_id) do
    attrs = stringify(attrs)
    days = parse_days(attrs["reminder_interval_days"] || attrs["days"] || 1)

    with {:ok, profile} <- fetch_profile(user_id, pack_id),
         {:ok, step} <- fetch_step(profile, pack_id, node_id) do
      row = get_or_new(user_id, pack_id, node_id)
      next_at = reminder_at(days)

      {:ok, row} =
        row
        |> NodeProgress.changeset(%{
          pack_id: pack_id,
          node_id: node_id,
          status: row.status || "open",
          needs_practice: true,
          struggle_count: (row.struggle_count || 0) + 1,
          reminder_interval_days: days,
          next_reminder_at: next_at
        })
        |> Repo.insert_or_update()

      note = maybe_save_futbol_note(user_id, step, attrs)

      {:ok,
       %{
         progress: row,
         step: step,
         note: note,
         easier: step.easier,
         message: "Sorun değil. #{step.easier} Sonra yine deneriz."
       }}
    end
  end

  def advance(user_id, node_id, pack_id) do
    with {:ok, profile} <- fetch_profile(user_id, pack_id),
         {:ok, step} <- fetch_step(profile, pack_id, node_id) do
      row = get_or_new(user_id, pack_id, node_id)
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      {:ok, row} =
        row
        |> NodeProgress.changeset(%{
          pack_id: pack_id,
          node_id: node_id,
          status: "done",
          mastery_stars: max(row.mastery_stars || 0, 1),
          needs_practice: false,
          next_reminder_at: nil,
          completed_at: row.completed_at || now
        })
        |> Repo.insert_or_update()

      {:ok, %{progress: row, step: step}}
    end
  end

  def set_reminder_days(user_id, node_id, days, pack_id) do
    days = parse_days(days)

    with {:ok, _profile} <- fetch_profile(user_id, pack_id) do
      row = get_or_new(user_id, pack_id, node_id)

      row
      |> NodeProgress.changeset(%{
        pack_id: pack_id,
        node_id: node_id,
        status: row.status || "open",
        needs_practice: true,
        reminder_interval_days: days,
        next_reminder_at: reminder_at(days)
      })
      |> Repo.insert_or_update()
    end
  end

  def weak_foot_checkin(user_id, pack_id) do
    with {:ok, profile} <- fetch_profile(user_id, pack_id) do
      today = LocalTime.today()

      if profile.weak_foot_on == today do
        {:ok, %{profile: profile, already?: true, message: "Kaldığın yerden devam!"}}
      else
        {:ok, profile} =
          profile
          |> Profile.changeset(%{weak_foot_on: today})
          |> Repo.update()

        {:ok, %{profile: profile, already?: false, message: "Kaldığın yerden devam!"}}
      end
    end
  end

  def weak_foot_done_today?(%Profile{weak_foot_on: day}), do: day == LocalTime.today()
  def weak_foot_done_today?(_), do: false

  defp curriculum?(nil), do: true
  defp curriculum?(%{kind: "curriculum"}), do: true
  defp curriculum?(%{steps: steps}) when is_list(steps) and steps != [], do: false
  defp curriculum?(_), do: true

  defp current_step(pack, path_id, progress) do
    steps = Packs.path_steps(pack, path_id)

    Enum.find(steps, fn step ->
      row = Map.get(progress, step.id)
      not done?(row)
    end) || List.last(steps)
  end

  defp resolve_step(pack, path_id, node_id) do
    Packs.path_step(pack, path_id, node_id) ||
      Packs.path_step(pack, @default_path, node_id) ||
      fallback_step(pack, node_id)
  end

  defp fallback_step(pack, node_id) do
    move = Packs.move(pack, node_id)

    if move do
      %{
        id: node_id,
        move_id: node_id,
        title: move.title,
        minutes: 3,
        reps: move.reps,
        target: move.target,
        tip: move.tip,
        easier: "Önce top dururken yavaşça 5 kez dene.",
        level: 1
      }
    else
      Enum.find_value(Packs.idol_paths(pack), fn path ->
        Packs.path_step(pack, path.id, node_id)
      end)
    end
  end

  defp fetch_step(profile, pack_id, node_id) do
    pack = Packs.get!(pack_id)
    path_id = active_path_id(profile)

    case resolve_step(pack, path_id, node_id) do
      %{} = step -> {:ok, step}
      _ -> {:error, :unknown_move}
    end
  end

  defp fetch_profile(user_id, pack_id) do
    case EAnyPanel.SkillPath.ensure_profile(user_id, pack_id) do
      {:ok, profile} -> {:ok, profile}
      other -> other
    end
  end

  defp get_or_new(user_id, pack_id, node_id) do
    case Repo.get_by(NodeProgress, user_id: user_id, pack_id: pack_id, node_id: node_id) do
      nil -> %NodeProgress{user_id: user_id, pack_id: pack_id, node_id: node_id}
      existing -> existing
    end
  end

  defp progress_map(user_id, pack_id) do
    Repo.all(from p in NodeProgress, where: p.user_id == ^user_id and p.pack_id == ^pack_id)
    |> Map.new(&{&1.node_id, &1})
  end

  defp done?(nil), do: false
  defp done?(%{status: "done"}), do: true
  defp done?(%{mastery_stars: stars}) when is_integer(stars) and stars >= 3, do: true
  defp done?(_), do: false

  defp reminder_state(state, %{needs_practice: true}),
    do: if(state == "locked", do: state, else: "needs_practice")

  defp reminder_state(state, _), do: state

  defp due_row?(%{needs_practice: true, next_reminder_at: nil}, _now), do: true

  defp due_row?(%{needs_practice: true, next_reminder_at: at}, now) do
    DateTime.compare(at, now) != :gt
  end

  defp due_row?(_, _), do: false

  defp reminder_at(days) do
    DateTime.utc_now()
    |> DateTime.add(days * 24 * 60 * 60, :second)
    |> DateTime.truncate(:second)
  end

  defp parse_days(days) when days in [1, 2, 3], do: days

  defp parse_days(days) when is_binary(days) do
    case Integer.parse(days) do
      {n, _} when n in [1, 2, 3] -> n
      _ -> 1
    end
  end

  defp parse_days(_), do: 1

  defp maybe_save_futbol_note(user_id, step, attrs) do
    note = attrs["note"] |> to_string() |> String.trim()
    save? = truthy?(attrs["save_note"])

    if save? and note != "" do
      {:ok, entry} =
        Hub.save(user_id, nil, %{
          "kind" => "note",
          "title" => String.slice("Futbol · #{step.title}", 0, 250),
          "body" => note,
          "status" => "open",
          "tags" => "Futbol",
          "category" => "futbol"
        })

      entry
    else
      nil
    end
  end

  defp truthy?(value) when value in [true, "true", "on", "1", 1], do: true
  defp truthy?(_), do: false

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp stringify(_), do: %{}
end
