defmodule EAnyPanel.Hub do
  @moduledoc "Owner-scoped notes, links and daily work records. Bodies are encrypted at rest."
  import Ecto.Query
  alias EAnyPanel.{Repo, HubEntry}

  def list(user_id, kind, query, month) do
    entries =
      Repo.all(
        from e in HubEntry,
          where: e.user_id == ^user_id and e.kind == ^kind,
          order_by: [desc: e.work_date, desc: e.updated_at, desc: e.id]
      )

    term = String.downcase(String.trim(query))

    Enum.filter(entries, fn e ->
      month_match =
        kind != "activity" or month == "" or
          (e.work_date && String.starts_with?(Date.to_iso8601(e.work_date), month))

      text_match =
        term == "" or
          Enum.any?(
            [e.title, e.body, e.category],
            &String.contains?(String.downcase(&1 || ""), term)
          )

      month_match and text_match
    end)
  end

  def get!(user_id, id),
    do: Repo.one!(from e in HubEntry, where: e.id == ^id and e.user_id == ^user_id)

  def save(user_id, nil, attrs),
    do: %HubEntry{user_id: user_id} |> HubEntry.changeset(attrs) |> Repo.insert()

  def save(user_id, id, attrs),
    do: get!(user_id, id) |> HubEntry.changeset(attrs) |> Repo.update()

  def delete(user_id, id), do: get!(user_id, id) |> Repo.delete()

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
