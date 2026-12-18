defmodule EAnyPanel.Content.Blocks.Domain do
  use EAnyPanel.Content.BlockType,
    type: "domain",
    label: "Domain",
    shareable?: false,
    view_keys: [:domains]

  def default_attrs, do: %{"domain_id" => nil, "name" => ""}

  def validate_attrs(attrs) when is_map(attrs) do
    name = Map.get(attrs, "name") || Map.get(attrs, :name) || ""
    {:ok, Map.put(attrs, "name", name)}
  end

  def validate_attrs(_), do: {:error, :invalid_attrs}

  def to_markdown(%{attrs: attrs}) do
    name = Map.get(attrs || %{}, "name", "")
    if name == "", do: "", else: "🌐 #{name}"
  end
end
