defmodule EAnyPanel.RemindersTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.{Accounts, Reminders}

  test "due reminders notify once and recurrence moves the next due time" do
    user = user()
    Phoenix.PubSub.subscribe(EAnyPanel.PubSub, "reminders:#{user.id}")
    past = DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second)

    {:ok, reminder} =
      Reminders.create(user.id, %{
        "title" => "Toplantı",
        "due_at" => DateTime.to_iso8601(past),
        "recurrence" => "daily"
      })

    assert [%{title: "Toplantı"}] = Reminders.due(user.id)
    assert Reminders.dispatch_due() >= 1
    assert_receive {:reminder_due, id, "Toplantı"}
    assert id == reminder.id
    notified = Reminders.get!(user.id, reminder.id)
    assert notified.notified_at
    assert Reminders.dispatch_due() == 0

    {:ok, next} = Reminders.mark_done(user.id, reminder.id)
    assert is_nil(next.done_at)
    assert DateTime.compare(next.due_at, DateTime.utc_now()) == :gt
  end

  test "a one-shot reminder stays done" do
    user = user()
    past = DateTime.utc_now() |> DateTime.add(-60, :second) |> DateTime.truncate(:second)

    {:ok, reminder} =
      Reminders.create(user.id, %{title: "Ara", due_at: DateTime.to_iso8601(past)})

    {:ok, done} = Reminders.mark_done(user.id, reminder.id)
    assert done.done_at
    assert Reminders.due(user.id) == []
    assert [_] = Reminders.list_done(user.id)
  end

  defp user do
    Accounts.create_user!(%{
      email: "rem#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end
end
