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

  test "complete_block is idempotent and does not reopen" do
    user =
      Accounts.create_user!(%{
        email: "todocomp#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    assert {:ok, block} = Content.add_todo(user.id, "Bitir")
    assert {:ok, done} = Content.complete_block(user.id, block.id)
    assert done.checked
    assert {:ok, still} = Content.complete_block(user.id, block.id)
    assert still.checked
  end

  test "due view aliases to reminders" do
    assert Content.normalize_view("due") == "reminders"
    assert Content.view_label("due") == "Anımsatıcılar"
  end
end
