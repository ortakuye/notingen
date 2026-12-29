defmodule EAnyPanel.SkillPath.League do
  @moduledoc """
  Idol League uses anonymous aggregate counts and weekly points only.
  No names, videos, or profile fields leave this summary.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.SkillPath.{Log, Packs, Profile}

  def standings(pack_id) when is_binary(pack_id) do
    pack = Packs.get!(pack_id)
    week_start = week_start()

    counts =
      Repo.all(
        from p in Profile,
          where: p.pack_id == ^pack_id and not is_nil(p.idol_id),
          group_by: p.idol_id,
          select: {p.idol_id, count(p.id)}
      )
      |> Map.new()

    weekly =
      Repo.all(
        from l in Log,
          join: p in Profile,
          on: p.user_id == l.user_id and p.pack_id == l.pack_id,
          where: l.pack_id == ^pack_id and l.inserted_at >= ^week_start and not is_nil(p.idol_id),
          group_by: p.idol_id,
          select: {p.idol_id, coalesce(sum(l.duration_min), 0), coalesce(sum(l.xp_awarded), 0)}
      )
      |> Map.new(fn {idol_id, minutes, points} ->
        {idol_id, %{minutes: minutes, points: points}}
      end)

    pack.idols
    |> Enum.map(fn idol ->
      week = Map.get(weekly, idol.id, %{minutes: 0, points: 0})

      %{
        idol_id: idol.id,
        name: idol.name,
        athlete_count: Map.get(counts, idol.id, 0),
        weekly_minutes: week.minutes,
        weekly_points: week.points
      }
    end)
    |> Enum.sort_by(&{-&1.weekly_points, -&1.athlete_count, &1.name})
  end

  def week_start do
    today = Date.utc_today()

    Date.add(today, 1 - Date.day_of_week(today))
    |> DateTime.new!(~T[00:00:00], "Etc/UTC")
  end
end
