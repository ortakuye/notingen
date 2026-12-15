defmodule EAnyPanel.Notes.CalendarProvider do
  @moduledoc """
  External calendar adapters.

  First ship: ICS file import/export.
  Google / Microsoft Graph: OAuth stubs (Later / owner secrets).
  """

  @callback id() :: String.t()
  @callback label() :: String.t()
  @callback enabled?() :: boolean()

  def providers do
    [
      %{id: "ics", label: "iCalendar (.ics)", enabled: true},
      %{id: "google", label: "Google Calendar", enabled: false, reason: "OAuth secret + onay"},
      %{
        id: "outlook",
        label: "Outlook / Microsoft 365",
        enabled: false,
        reason: "Graph OAuth + onay"
      },
      %{id: "caldav", label: "CalDAV", enabled: false, reason: "Later"},
      %{id: "webcal", label: "webcal abonelik", enabled: false, reason: "Later"}
    ]
  end
end
