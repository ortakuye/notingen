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
end
