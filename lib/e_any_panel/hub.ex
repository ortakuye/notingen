defmodule EAnyPanel.Hub do
  @moduledoc "Owner-scoped notes, links and daily work records. Bodies are encrypted at rest."
  import Ecto.Query
  alias EAnyPanel.{Repo, HubEntry}

  def list(user_id, kind, query, month) do
    entries =
      Repo.all(
        from e in HubEntry,
          where: e.user_id == ^user_id and e.kind == ^kind,
          order_by: [desc: e.pinned, desc: e.work_date, desc: e.updated_at, desc: e.id]
      )

    term = String.downcase(String.trim(query))

    Enum.filter(entries, fn e ->
      month_match =
        kind != "activity" or month == "" or
          (e.work_date && String.starts_with?(Date.to_iso8601(e.work_date), month))

      text_match =
        term == "" or
          Enum.any?(
            [e.title, e.body, e.category, e.tags],
            &String.contains?(String.downcase(&1 || ""), term)
          )

      month_match and text_match
    end)
  end

  def toggle_pin(user_id, id) do
    entry = get!(user_id, id)
    entry |> HubEntry.changeset(%{pinned: !entry.pinned}) |> Repo.update()
  end

  def get!(user_id, id),
    do: Repo.one!(from e in HubEntry, where: e.id == ^id and e.user_id == ^user_id)

  def save(user_id, nil, attrs) do
    attrs = ensure_private_default(attrs)
    %HubEntry{user_id: user_id} |> HubEntry.changeset(attrs) |> Repo.insert()
  end

  def save(user_id, id, attrs) do
    # Visibility can only leave private through Sharing.share!/3, never via save/3.
    attrs = Map.drop(stringify(attrs), ["visibility", "public_slug", "shared_at"])
    get!(user_id, id) |> HubEntry.changeset(attrs) |> Repo.update()
  end

  def delete(user_id, id), do: get!(user_id, id) |> Repo.delete()

  def get_for_reader(actor, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} ->
        case Repo.get(HubEntry, int) do
          nil ->
            {:error, :not_found}

          entry ->
            case EAnyPanel.Privacy.authorize_read!(actor, entry) do
              :ok -> {:ok, entry}
              {:error, reason} -> {:error, reason}
            end
        end

      _ ->
        {:error, :not_found}
    end
  end

  defp ensure_private_default(attrs) do
    attrs
    |> stringify()
    |> Map.put("visibility", "private")
    |> Map.put("public_slug", nil)
    |> Map.put("shared_at", nil)
  end

  defp stringify(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  def totals(entries) do
    entries
    |> Enum.group_by(&(&1.category || "Genel"))
    |> Enum.map(fn {name, rows} ->
      %{
        name: name,
        minutes: Enum.sum(Enum.map(rows, & &1.minutes)),
        count: length(rows),
        open: Enum.count(rows, &(&1.status != "done"))
      }
    end)
    |> Enum.sort_by(& &1.name)
  end
end
