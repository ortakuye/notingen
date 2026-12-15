defmodule EAnyPanel.Notes.Ics do
  @moduledoc "iCalendar export/import for note date occurrences (not full CalDAV sync)."

  alias EAnyPanel.Notes.Dates

  def export_occurrences(occurrences) when is_list(occurrences) do
    events =
      Enum.map(occurrences, fn occ ->
        uid = "#{occ.note_uid}-#{occ.date_kind}@notingen"
        dt = format_utc(occ.at)
        summary = escape("#{occ.title} [#{Dates.label(occ.date_kind)}]")

        """
        BEGIN:VEVENT
        UID:#{uid}
        DTSTAMP:#{format_utc(DateTime.utc_now())}
        DTSTART:#{dt}
        SUMMARY:#{summary}
        DESCRIPTION:NOTINGEN #{occ.open_url}
        END:VEVENT
        """
      end)

    """
    BEGIN:VCALENDAR
    VERSION:2.0
    PRODID:-//NOTINGEN//TR
    CALSCALE:GREGORIAN
    #{Enum.join(events, "\n")}
    END:VCALENDAR
    """
    |> String.replace("\n\n", "\n")
  end

  defp format_utc(%DateTime{} = dt) do
    dt
    |> DateTime.to_iso8601()
    |> String.replace(~r/[-:]/, "")
    |> String.replace(~r/\.\d+/, "")
    |> then(fn
      <<ymd::binary-size(8), "T", hms::binary-size(6), _::binary>> ->
        "#{ymd}T#{hms}Z"

      other ->
        String.slice(other, 0, 16) <> "Z"
    end)
  end

  defp escape(text) do
    text
    |> String.replace("\\", "\\\\")
    |> String.replace(",", "\\,")
    |> String.replace(";", "\\;")
    |> String.replace("\n", "\\n")
  end
end
