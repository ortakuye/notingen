defmodule EAnyPanel.SkillPath.Packs do
  @moduledoc "Pack registry. New disciplines register here without changing core logic."

  @packs [
    EAnyPanel.SkillPath.Packs.Football,
    EAnyPanel.SkillPath.Packs.Fitness,
    EAnyPanel.SkillPath.Packs.Chess
  ]

  def all, do: Enum.map(@packs, & &1.spec())

  def playable, do: Enum.filter(all(), & &1.playable?)

  def get(id) when is_binary(id) do
    wanted = activity_slug(id)

    Enum.find_value(@packs, fn mod ->
      spec = mod.spec()

      if spec.id == id or activity_slug(spec) == wanted do
        spec
      end
    end)
  end

  def get!(id) do
    get(id) || raise ArgumentError, "unknown skill pack: #{id}"
  end

  def default_id, do: "football"

  def default_path_id(pack) when is_map(pack) do
    Map.get(pack, :default_path) || "genel"
  end

  def default_path_id(pack_id) when is_binary(pack_id) do
    pack_id |> get() |> default_path_id()
  end

  def default_path_id(_), do: "genel"

  def progressive_reps?(pack) when is_map(pack), do: Map.get(pack, :progression) == "reps"
  def progressive_reps?(_), do: false

  def rep_ladder(pack, step \\ nil) do
    cond do
      is_map(step) and is_list(step[:ladder]) and step.ladder != [] -> step.ladder
      is_map(pack) and is_list(pack[:rep_ladder]) and pack.rep_ladder != [] -> pack.rep_ladder
      true -> [1, 2, 3, 5, 8, 10, 15, 20]
    end
  end

  def note_tag(pack) when is_map(pack), do: Map.get(pack, :note_tag) || pack.label
  def note_tag(_), do: "Futbol"

  def note_category(pack) when is_map(pack) do
    Map.get(pack, :note_category) || String.downcase(pack.label || "futbol")
  end

  def note_category(_), do: "futbol"

  def cover_folder(pack_id) when pack_id in ["football", "futbol"], do: "futbol"
  def cover_folder(pack_id) when is_binary(pack_id), do: pack_id
  def cover_folder(_), do: "futbol"

  def activity_slug(%{activity_slug: slug}) when is_binary(slug) and slug != "", do: slug
  def activity_slug(%{id: id}), do: activity_slug(id)
  def activity_slug("football"), do: "futbol"
  def activity_slug("futbol"), do: "futbol"
  def activity_slug("chess"), do: "satranc"
  def activity_slug("satranc"), do: "satranc"
  def activity_slug("satranç"), do: "satranc"
  def activity_slug(id) when is_binary(id), do: id
  def activity_slug(_), do: "futbol"

  def pack_id_for(id_or_slug) when is_binary(id_or_slug) do
    case get(id_or_slug) do
      %{id: id} -> id
      _ -> nil
    end
  end

  def pack_id_for(_), do: nil

  def move(pack, move_id) when is_map(pack) do
    Enum.find(pack.moves, &(&1.id == move_id))
  end

  def find_move(move_id) when is_binary(move_id) do
    Enum.find_value(all(), fn pack ->
      case move(pack, move_id) do
        nil -> nil
        found -> {pack, found}
      end
    end)
  end

  def find_move(_), do: nil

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

  def idol_path(pack, _) do
    default = default_path_id(pack)

    Enum.find(idol_paths(pack), &(&1.id == default)) || List.first(idol_paths(pack)) ||
      default_genel_path(pack)
  end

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
