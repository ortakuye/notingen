defmodule EAnyPanel.NotesStorageTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Notes}
  alias EAnyPanel.Notes.Dates
  alias EAnyPanel.LocalTime

  defp user! do
    Accounts.create_user!(%{
      email: "mdnotes#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "create fills only document_date today; due and completed stay empty" do
    user = user!()
    today = LocalTime.today()

    assert {:ok, note} =
             Notes.create_note(user.id, %{
               "title" => "Köksan TRM",
               "body" => "kavramsal",
               "storage_targets" => ["server"]
             })

    assert note.document_date == today
    assert is_nil(note.due_at)
    assert is_nil(note.completed_at)
    assert note.body =~ "kavramsal"
  end

  test "without server target body is not stored on server" do
    user = user!()

    assert {:ok, note} =
             Notes.create_note(user.id, %{
               "title" => "Yerel",
               "body" => "gizli içerik",
               "storage_targets" => ["desktop"]
             })

    assert is_nil(note.body)
    assert "desktop" in note.storage_targets
    refute Notes.Storage.server_selected?(note.storage_targets)
  end

  test "complete fills completed_at; reopen clears it; overdue is computed" do
    user = user!()
    past = DateTime.utc_now() |> DateTime.add(-86_400, :second) |> DateTime.truncate(:second)

    assert {:ok, note} =
             Notes.create_note(user.id, %{
               "title" => "Vade",
               "body" => "x",
               "storage_targets" => ["server"],
               "due_at" => past
             })

    assert Dates.overdue?(note)

    assert {:ok, done} = Notes.complete_note(user.id, note.id)
    assert done.completed_at
    assert done.workflow_status == "done"
    refute Dates.overdue?(done)
    assert %{on_time?: false} = Dates.completion_metrics(done)

    assert {:ok, open} = Notes.reopen_note(user.id, done.id)
    assert is_nil(open.completed_at)
    assert open.workflow_status == "open"
  end

  test "calendar_events can show same note under multiple date kinds" do
    user = user!()
    today = LocalTime.today()

    assert {:ok, note} =
             Notes.create_note(user.id, %{
               "title" => "Çok tarih",
               "body" => "x",
               "storage_targets" => ["server"],
               "document_date" => today,
               "due_at" =>
                 DateTime.new!(today, ~T[17:00:00], "Etc/UTC")
                 |> DateTime.add(-LocalTime.offset_seconds(), :second)
             })

    events =
      Notes.calendar_events(user.id, date_kinds: ["document_date", "due_at", "created_at"])

    kinds = events |> Enum.filter(&(&1.note_uid == note.note_uid)) |> Enum.map(& &1.date_kind)
    assert "document_date" in kinds
    assert "due_at" in kinds
    assert "created_at" in kinds
  end

  test "github listed as first-class storage target" do
    assert "github" in Notes.Storage.first_class()
    assert Notes.Storage.label("github") == "GitHub"
  end
end
