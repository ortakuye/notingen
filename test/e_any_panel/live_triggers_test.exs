defmodule EAnyPanel.LiveTriggersTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, Hub, LiveTriggers, VaultRequests}

  defp user! do
    Accounts.create_user!(%{
      email: "trg#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "date_before trigger fires an approval card" do
    user = user!()
    Capabilities.enable(user.id, "live_triggers")

    {:ok, note} =
      Hub.save(user.id, nil, %{
        kind: "note",
        title: "Poliçe",
        body: "",
        status: "open",
        minutes: 0
      })

    due = Date.utc_today() |> Date.add(1) |> Date.to_iso8601()

    assert {:ok, trigger} =
             LiveTriggers.create(user.id, note.id, %{
               "kind" => "date_before",
               "days_before" => 3,
               "due_at" => due,
               "title" => "Poliçe bitiyor"
             })

    assert LiveTriggers.evaluate_due() >= 1
    pending = VaultRequests.list_pending(user.id)
    assert Enum.any?(pending, &(&1.source_ref == "live_trigger:#{trigger.id}"))
  end
end
