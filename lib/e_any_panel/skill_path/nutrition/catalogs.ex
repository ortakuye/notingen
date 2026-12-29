defmodule EAnyPanel.SkillPath.Nutrition.Catalogs do
  @moduledoc """
  Nutrition catalog registry. Add a sport by implementing Catalog and listing it here.
  """

  @catalogs [
    EAnyPanel.SkillPath.Nutrition.Catalogs.Futbol,
    EAnyPanel.SkillPath.Nutrition.Catalogs.Fitness,
    EAnyPanel.SkillPath.Nutrition.Catalogs.Satranc
  ]

  def all, do: Enum.map(@catalogs, & &1.spec())

  def list do
    Enum.map(all(), fn spec ->
      %{
        activity_slug: spec.activity_slug,
        pack_id: spec.pack_id,
        label: spec.label
      }
    end)
  end

  def get(slug) when is_binary(slug) do
    needle = normalize(slug)

    Enum.find_value(all(), fn spec ->
      aliases = Enum.map(spec.aliases || [spec.activity_slug], &normalize/1)

      if needle in aliases or needle == spec.activity_slug or needle == spec.pack_id do
        spec
      end
    end)
  end

  def get(_), do: nil

  def get!(slug) do
    get(slug) || raise ArgumentError, "unknown nutrition activity: #{inspect(slug)}"
  end

  def for_pack(pack_id) when is_binary(pack_id) do
    Enum.find(all(), &(&1.pack_id == pack_id)) || get(pack_id)
  end

  def for_pack(_), do: nil

  def default_slug, do: "futbol"

  defp normalize(value) do
    value
    |> to_string()
    |> String.trim()
    |> String.downcase()
    |> String.replace("ç", "c")
    |> String.replace("ı", "i")
  end
end
