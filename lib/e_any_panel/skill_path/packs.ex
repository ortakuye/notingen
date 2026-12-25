defmodule EAnyPanel.SkillPath.Packs do
  @moduledoc "Pack registry. New disciplines register here without changing core logic."

  @packs [
    EAnyPanel.SkillPath.Packs.Football,
    EAnyPanel.SkillPath.Packs.Chess
  ]

  def all, do: Enum.map(@packs, & &1.spec())

  def playable, do: Enum.filter(all(), & &1.playable?)

  def get(id) when is_binary(id) do
    Enum.find_value(@packs, fn mod ->
      spec = mod.spec()
      if spec.id == id, do: spec
    end)
  end

  def get!(id) do
    get(id) || raise ArgumentError, "unknown skill pack: #{id}"
  end

  def default_id, do: "football"

  def move(pack, move_id) when is_map(pack) do
    Enum.find(pack.moves, &(&1.id == move_id))
  end

  def idol(pack, idol_id) when is_map(pack) do
    Enum.find(pack.idols, &(&1.id == idol_id))
  end

  def node_ids(pack) do
    pack.units |> Enum.flat_map(& &1.node_ids)
  end

  def idol_paths(pack) when is_map(pack) do
    case Map.get(pack, :idol_paths) do
      paths when is_list(paths) and paths != [] -> paths
      _ -> [default_genel_path(pack)]
    end
  end

  def idol_path(pack, path_id) when is_map(pack) and is_binary(path_id) do
    Enum.find(idol_paths(pack), &(&1.id == path_id))
  end

  def idol_path(pack, _), do: idol_path(pack, "genel") || default_genel_path(pack)

  def path_steps(pack, path_id) when is_map(pack) do
    path = idol_path(pack, path_id) || default_genel_path(pack)

    case path[:steps] || path["steps"] do
      steps when is_list(steps) and steps != [] ->
        steps

      _ ->
        pack
        |> node_ids()
        |> Enum.map(fn move_id ->
          move = move(pack, move_id)

          %{
            id: move_id,
            move_id: move_id,
            title: (move && move.title) || move_id,
            minutes: 3,
            reps: (move && move.reps) || 10,
            target: (move && move.target) || "10 tekrar",
            tip: (move && move.tip) || "Yavaş başla, ritmi koru.",
            easier: "Önce top dururken yavaşça 5 kez dene.",
            level: 1
          }
        end)
    end
  end

  def path_step(pack, path_id, step_id) do
    Enum.find(path_steps(pack, path_id), &(&1.id == step_id))
  end

  defp default_genel_path(pack) do
    %{
      id: "genel",
      idol_id: nil,
      title: "Genel Futbol Yolu",
      slogan: "Beş ünite, adım adım",
      kind: "curriculum",
      steps: nil,
      pack_id: pack.id
    }
  end
end
