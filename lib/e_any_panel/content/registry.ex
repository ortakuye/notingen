defmodule EAnyPanel.Content.Registry do
  @moduledoc "Pluggable block-type registry. New modules register without touching the editor core."

  alias EAnyPanel.Content.Blocks

  @modules [
    Blocks.Paragraph,
    Blocks.Heading,
    Blocks.Todo,
    Blocks.ChecklistItem,
    Blocks.Link,
    Blocks.PriceWatch,
    Blocks.Password,
    Blocks.Domain,
    Blocks.Image,
    Blocks.File,
    Blocks.Divider
  ]

  def all, do: @modules

  def get(type) when is_binary(type) do
    Enum.find(@modules, &(&1.type() == type))
  end

  def get!(type) when is_binary(type) do
    case get(type) do
      nil -> raise ArgumentError, "unknown block type: #{type}"
      mod -> mod
    end
  end

  def labels do
    Enum.map(@modules, &{&1.type(), &1.label()})
  end

  def view_types(view) when is_atom(view) do
    @modules
    |> Enum.filter(&(view in &1.view_keys()))
    |> Enum.map(& &1.type())
  end

  def shareable?(type) do
    case get(type) do
      nil -> false
      mod -> mod.shareable?()
    end
  end
end
