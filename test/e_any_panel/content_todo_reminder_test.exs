defmodule EAnyPanel.ContentTodoReminderTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Content, Reminders}

  test "due todo dual-writes reminder for scheduler" do
    user =
      Accounts.create_user!(%{
        email: "todorem#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    due = DateTime.utc_now() |> DateTime.add(3600, :second) |> DateTime.truncate(:second)
    assert {:ok, block} = Content.add_todo(user.id, "Zamanli is", due)
    assert block.legacy_table == "reminders"
    assert is_integer(block.legacy_id)
    assert [_] = Reminders.list_open(user.id)

    assert {:ok, toggled} = Content.toggle_block(user.id, block.id)
    assert toggled.checked
    assert Reminders.list_open(user.id) == []
  end
end
