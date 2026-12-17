defmodule EAnyPanel.Reminders do
  @moduledoc """
  Personal reminders with a due time, recurrence and a done state.
  """

  import Ecto.Query, warn: false
  alias EAnyPanel.Repo
  alias EAnyPanel.Reminders.{Notifier, Reminder}

  def list_open(user_id) do
    Repo.all(
      from r in Reminder,
        where: r.user_id == ^user_id and is_nil(r.done_at),
        order_by: [asc: r.due_at]
    )
  end

  def list_done(user_id, limit \\ 20) do
    Repo.all(
      from r in Reminder,
        where: r.user_id == ^user_id and not is_nil(r.done_at),
        order_by: [desc: r.done_at],
        limit: ^limit
    )
  end

  def due(user_id, now \\ DateTime.utc_now()) do
    now = DateTime.truncate(now, :second)

    Repo.all(
      from r in Reminder,
        where: r.user_id == ^user_id and is_nil(r.done_at) and r.due_at <= ^now,
        order_by: [asc: r.due_at]
    )
  end

  def get(user_id, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> Repo.get_by(Reminder, id: int, user_id: user_id)
      _ -> nil
    end
  end

  def get!(user_id, id) do
    get(user_id, id) || raise Ecto.NoResultsError, queryable: Reminder
  end

  def create(user_id, attrs) do
    %Reminder{user_id: user_id}
    |> Reminder.changeset(normalize(attrs))
    |> Repo.insert()
  end

  def update(user_id, id, attrs) do
    case get(user_id, id) do
      nil -> {:error, :not_found}
      reminder -> update_reminder(reminder, attrs)
    end
  end

  defp update_reminder(reminder, attrs) do
    changeset = Reminder.changeset(reminder, normalize(attrs))

    changeset =
      if Ecto.Changeset.changed?(changeset, :due_at) do
        Ecto.Changeset.put_change(changeset, :notified_at, nil)
      else
        changeset
      end

    Repo.update(changeset)
  end

  def mark_done(user_id, id, now \\ DateTime.utc_now()) do
    now = DateTime.truncate(now, :second)
    reminder = get!(user_id, id)

    changeset =
      case reminder.recurrence do
        "none" ->
          Ecto.Changeset.change(reminder, done_at: now)

        recurrence ->
          Ecto.Changeset.change(reminder,
            due_at: advance(reminder.due_at, recurrence, now),
            notified_at: nil,
            done_at: nil
          )
      end

    Repo.update(changeset)
  end

  def delete(user_id, id) do
    case get(user_id, id) do
      nil -> {:error, :not_found}
      reminder -> Repo.delete(reminder)
    end
  end

  def dispatch_due(now \\ DateTime.utc_now()) do
    now = DateTime.truncate(now, :second)

    reminders =
      Repo.all(
        from r in Reminder,
          where:
            is_nil(r.done_at) and r.due_at <= ^now and
              (is_nil(r.notified_at) or r.notified_at < r.due_at),
          limit: 50
      )

    Enum.each(reminders, fn reminder ->
      Notifier.deliver(reminder)
      reminder |> Ecto.Changeset.change(notified_at: now) |> Repo.update()
    end)

    length(reminders)
  end

  defp advance(due, "daily", now), do: step_until(due, now, &DateTime.add(&1, 1, :day))
  defp advance(due, "weekly", now), do: step_until(due, now, &DateTime.add(&1, 7, :day))
  defp advance(due, "monthly", now), do: step_until(due, now, &add_month/1)
  defp advance(due, _, now), do: step_until(due, now, &DateTime.add(&1, 1, :day))

  defp step_until(due, now, fun) do
    next = due |> fun.() |> DateTime.truncate(:second)

    if DateTime.compare(next, now) == :gt do
      next
    else
      step_until(next, now, fun)
    end
  end

  defp add_month(%DateTime{} = datetime) do
    date = DateTime.to_date(datetime)
    time = datetime |> DateTime.to_time() |> Time.truncate(:second)
    month_index = date.year * 12 + date.month
    year = div(month_index, 12)
    month = rem(month_index, 12) + 1
    day = min(date.day, Date.days_in_month(Date.new!(year, month, 1)))

    case DateTime.new(Date.new!(year, month, day), time, datetime.time_zone) do
      {:ok, next} -> next
      _ -> DateTime.add(datetime, 30, :day)
    end
  end

  defp normalize(attrs) do
    attrs = stringify(attrs)

    Map.update(attrs, "due_at", nil, fn
      <<_::binary-size(16)>> = value -> value <> ":00Z"
      value -> value
    end)
  end

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), value}
      pair -> pair
    end)
  end
end
