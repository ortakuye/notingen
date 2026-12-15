defmodule EAnyPanel.Notes.Dates do
  @moduledoc """
  Date UX and calendar projections for MdNotes.

  Create flow: only `document_date` is auto-filled (today in Türkiye).
  `due_at` / `completed_at` stay empty until the user differentiates them.
  `created_at` is system-only and never moved by drag-and-drop.
  """

  alias EAnyPanel.LocalTime
  alias EAnyPanel.Notes.MdNote

  @date_kinds ~w(created_at document_date due_at completed_at)

  def date_kinds, do: @date_kinds

  def label("created_at"), do: "Kayıt tarihi"
  def label("document_date"), do: "Belge tarihi"
  def label("due_at"), do: "Vade tarihi"
  def label("completed_at"), do: "Gerçekleşme"
  def label(other), do: other

  def color("created_at"), do: "#2563eb"
  def color("document_date"), do: "#7c3aed"
  def color("due_at"), do: "#ea580c"
  def color("completed_at"), do: "#16a34a"
  def color("overdue"), do: "#dc2626"
  def color("cancelled"), do: "#404040"
  def color(_), do: "#0d9488"

  @doc "Defaults for a brand-new note: one date only."
  def create_defaults(attrs \\ %{}) do
    today = LocalTime.today()

    %{
      "document_date" =>
        Map.get(attrs, "document_date") || Map.get(attrs, :document_date) || today,
      "timezone" => Map.get(attrs, "timezone") || "Europe/Istanbul",
      "all_day" => Map.get(attrs, "all_day", true),
      "workflow_status" => Map.get(attrs, "workflow_status") || "note",
      "priority" => Map.get(attrs, "priority") || "normal"
    }
  end

  @doc """
  Overdue is computed — it does not change workflow_status.
  Only when due_at is set, not completed, and past now.
  """
  def overdue?(%MdNote{due_at: nil}), do: false
  def overdue?(%MdNote{completed_at: %DateTime{}}), do: false

  def overdue?(%MdNote{workflow_status: status}) when status in ~w(done cancelled archived),
    do: false

  def overdue?(%MdNote{due_at: %DateTime{} = due}) do
    DateTime.compare(due, DateTime.utc_now()) == :lt
  end

  def overdue?(_), do: false

  def completion_metrics(
        %MdNote{due_at: %DateTime{} = due, completed_at: %DateTime{} = done} = note
      ) do
    due_day = istanbul_date(due)
    done_day = istanbul_date(done)
    delta = Date.diff(done_day, due_day)

    %{
      days_early: if(delta < 0, do: -delta, else: 0),
      days_late: if(delta > 0, do: delta, else: 0),
      on_time?: delta <= 0,
      planned_minutes: note.planned_minutes,
      actual_minutes: note.actual_minutes
    }
  end

  def completion_metrics(_), do: nil

  @doc "Expand a note into calendar occurrences for selected date kinds (same note_uid)."
  def calendar_occurrences(%MdNote{} = note, kinds \\ @date_kinds) do
    kinds
    |> Enum.filter(&(&1 in @date_kinds))
    |> Enum.flat_map(fn kind ->
      case occurrence_at(note, kind) do
        nil ->
          []

        at ->
          [
            %{
              note_id: note.id,
              note_uid: note.note_uid,
              title: note.title,
              date_kind: kind,
              at: at,
              all_day: note.all_day || kind == "document_date",
              color:
                if(overdue?(note) and kind == "due_at", do: color("overdue"), else: color(kind)),
              workflow_status: note.workflow_status,
              overdue?: overdue?(note) and kind == "due_at",
              open_url: "/admin/notingen/dosyalar?note=#{note.id}"
            }
          ]
      end
    end)
  end

  defp occurrence_at(%MdNote{inserted_at: at}, "created_at"), do: at
  defp occurrence_at(%MdNote{document_date: nil}, "document_date"), do: nil

  defp occurrence_at(%MdNote{document_date: %Date{} = d}, "document_date") do
    DateTime.new!(d, ~T[00:00:00], "Etc/UTC")
  end

  defp occurrence_at(%MdNote{due_at: at}, "due_at"), do: at
  defp occurrence_at(%MdNote{completed_at: at}, "completed_at"), do: at
  defp occurrence_at(_, _), do: nil

  defp istanbul_date(%DateTime{} = dt) do
    dt
    |> DateTime.add(LocalTime.offset_seconds(), :second)
    |> DateTime.to_date()
  end
end
