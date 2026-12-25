defmodule EAnyPanel.SkillPath.Generator do
  @moduledoc """
  Builds a balanced session from pack data: skill, conditioning, mini challenge.
  Environment, duration, age, idol strengths and recent logs drive the mix.
  """

  alias EAnyPanel.SkillPath.Packs

  def generate(pack, opts) when is_map(pack) do
    env_id = Keyword.get(opts, :environment, default_env(pack))
    duration = Keyword.get(opts, :duration, 15) |> to_int(15)
    age = Keyword.get(opts, :age)
    idol = Packs.idol(pack, Keyword.get(opts, :idol_id))
    recent_axes = Keyword.get(opts, :recent_axes, [])

    env = Enum.find(pack.environments, &(&1.id == env_id)) || List.first(pack.environments)
    pool = eligible_moves(pack, env)
    skill_pool = Enum.filter(pool, &(&1.kind == "skill"))
    condition_pool = Enum.filter(pool, &(&1.kind in ["condition", "mind"]))

    skill_n = skill_count(duration)
    skills = pick_skills(skill_pool, skill_n, idol, recent_axes)
    condition = pick_condition(condition_pool, env, age)
    challenge = mini_challenge(skills, duration, pack)

    minutes = split_minutes(duration, length(skills))

    %{
      environment: env,
      duration: duration,
      age: age,
      idol: idol,
      blocks: [
        %{
          kind: "skill",
          title: "Teknik / hareket",
          items: Enum.zip(skills, minutes.skill) |> Enum.map(&skill_item/1)
        },
        %{
          kind: "condition",
          title: condition_title(age),
          items: [condition_item(condition, minutes.condition)]
        },
        %{
          kind: "challenge",
          title: "Mini meydan okuma",
          items: [challenge]
        }
      ]
    }
  end

  defp default_env(pack), do: pack.environments |> List.first() |> Map.get(:id)

  defp eligible_moves(pack, env) do
    pack.moves
    |> Enum.filter(fn move ->
      env.id in (move.environments || [move.environment]) and
        (not env.quiet? or move.home_safe? or move.quiet?)
    end)
    |> case do
      [] -> pack.moves
      list -> list
    end
  end

  defp skill_count(duration) when duration <= 10, do: 1
  defp skill_count(duration) when duration <= 20, do: 2
  defp skill_count(_), do: 3

  defp pick_skills(pool, n, idol, recent_axes) do
    strengths = (idol && idol.strengths) || []

    pool
    |> Enum.sort_by(fn move ->
      idol_boost = if move.axis in strengths, do: 0, else: 1
      recent_boost = if move.axis in recent_axes, do: 1, else: 0
      {idol_boost, recent_boost, move.id}
    end)
    |> Enum.take(n)
    |> case do
      [] -> Enum.take(pool, n)
      list -> list
    end
  end

  defp pick_condition(pool, env, age) do
    youth? = is_integer(age) and age <= 12

    pool
    |> Enum.filter(fn move ->
      cond do
        env.quiet? -> move.quiet? or move.home_safe?
        youth? -> move.id not in ["sprint-10m"] or env.space == "large"
        true -> true
      end
    end)
    |> List.first() || List.first(pool) ||
      %{
        id: "easy-move",
        title: "Hafif ısınma",
        target: "3 dk",
        steps: ["Yerinde yürü.", "Omuz çevir.", "Nefesini düzenle."],
        tip: "Acele etme.",
        axis: "physical"
      }
  end

  defp mini_challenge(skills, duration, pack) do
    move = List.first(skills) || List.first(pack.moves)
    target = max(div(duration, 2), 6)

    %{
      move_id: move && move.id,
      title: "Kendi rekorunu kır",
      detail: "#{move && move.title}: #{target} temiz tekrar veya #{duration} dk odak.",
      target_reps: target,
      minutes: 2
    }
  end

  defp split_minutes(duration, skill_n) do
    challenge = 2
    condition = max(div(duration, 4), 3)
    skill_total = max(duration - challenge - condition, skill_n)
    each = max(div(skill_total, max(skill_n, 1)), 2)
    %{skill: List.duplicate(each, skill_n), condition: condition, challenge: challenge}
  end

  defp skill_item({move, minutes}) do
    %{
      move_id: move.id,
      title: move.title,
      minutes: minutes,
      target: move.target,
      axis: move.axis
    }
  end

  defp condition_item(move, minutes) do
    %{
      move_id: move.id,
      title: move.title,
      minutes: minutes,
      target: move.target,
      axis: move.axis
    }
  end

  defp condition_title(age) when is_integer(age) and age <= 12, do: "Yaşa uygun çeviklik"
  defp condition_title(_), do: "Kondisyon ve çeviklik"

  defp to_int(v, _default) when is_integer(v), do: v

  defp to_int(v, default) when is_binary(v) do
    case Integer.parse(v) do
      {n, ""} -> n
      _ -> default
    end
  end

  defp to_int(_, default), do: default
end
