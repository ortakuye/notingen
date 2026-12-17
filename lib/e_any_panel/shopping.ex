defmodule EAnyPanel.Shopping do
  @moduledoc """
  Named shopping lists and their items. Each row belongs to one user.
  """

  import Ecto.Query, warn: false
  alias EAnyPanel.Repo
  alias EAnyPanel.Shopping.{Item, List}

  def list_lists(user_id) do
    Repo.all(from l in List, where: l.user_id == ^user_id, order_by: l.name)
  end

  def get_list(user_id, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> Repo.get_by(List, id: int, user_id: user_id)
      _ -> nil
    end
  end

  def create_list(user_id, attrs) do
    %List{user_id: user_id}
    |> List.changeset(stringify(attrs))
    |> Repo.insert()
  end

  def get_or_create_list(user_id, name) do
    name =
      name
      |> to_string()
      |> String.trim()
      |> case do
        "" -> "Alışveriş"
        other -> other
      end

    case Repo.get_by(List, user_id: user_id, name: name) do
      nil -> create_list(user_id, %{"name" => name})
      list -> {:ok, list}
    end
  end

  def delete_list(user_id, id) do
    case get_list(user_id, id) do
      nil -> {:error, :not_found}
      list -> Repo.delete(list)
    end
  end

  def list_items(user_id, list_id) do
    list_id = normalize_id(list_id)

    Repo.all(
      from i in Item,
        where: i.user_id == ^user_id and i.shopping_list_id == ^list_id,
        order_by: [asc: i.checked, asc: i.id]
    )
  end

  def list_items(user_id) do
    Repo.all(
      from i in Item,
        where: i.user_id == ^user_id,
        join: l in assoc(i, :shopping_list),
        preload: [shopping_list: l],
        order_by: [asc: l.name, asc: i.checked, asc: i.id]
    )
  end

  def add_item(user_id, list_name, attrs) do
    attrs = stringify(attrs)

    with {:ok, list} <- get_or_create_list(user_id, list_name) do
      %Item{user_id: user_id, shopping_list_id: list.id}
      |> Item.changeset(attrs)
      |> Repo.insert()
    end
  end

  def toggle_item(user_id, id) do
    case item(user_id, id) do
      nil ->
        {:error, :not_found}

      item ->
        item
        |> Ecto.Changeset.change(checked: not item.checked)
        |> Repo.update()
    end
  end

  def clear_checked(user_id, list_id) do
    case get_list(user_id, list_id) do
      nil ->
        {:error, :not_found}

      list ->
        {count, _} =
          Repo.delete_all(
            from i in Item,
              where:
                i.user_id == ^user_id and i.shopping_list_id == ^list.id and i.checked == true
          )

        {:ok, count}
    end
  end

  def delete_item(user_id, id) do
    case item(user_id, id) do
      nil -> {:error, :not_found}
      item -> Repo.delete(item)
    end
  end

  defp item(user_id, id) do
    case normalize_id(id) do
      nil -> nil
      int -> Repo.get_by(Item, id: int, user_id: user_id)
    end
  end

  defp normalize_id(id) when is_integer(id), do: id

  defp normalize_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {int, ""} -> int
      _ -> nil
    end
  end

  defp normalize_id(_), do: nil

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), value}
      pair -> pair
    end)
  end
end
