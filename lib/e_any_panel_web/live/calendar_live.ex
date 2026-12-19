defmodule EAnyPanelWeb.CalendarLive do
  @moduledoc "NOTINGEN takvim: belge/vade/gerçekleşme/kayıt türleri, aynı not birden fazla görünüm."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Notes
  alias EAnyPanel.Notes.Dates
  alias EAnyPanel.LocalTime
  alias EAnyPanelWeb.MobileShell

  @impl true
  def mount(_params, _session, socket) do
    today = LocalTime.today()

    {:ok,
     socket
     |> assign(
       page_title: "Calendar",
       view: "month",
       cursor: today,
       date_kinds: ["document_date", "due_at"],
       events: [],
       selected_note: nil
     )
     |> load_events()}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    socket =
      socket
      |> maybe_assign_view(params["view"])
      |> maybe_assign_kinds(params["kinds"])
      |> maybe_select_note(params["note"])
      |> load_events()

    {:noreply, socket}
  end

  @impl true
  def handle_event("set_view", %{"view" => view}, socket)
      when view in ~w(day week month agenda) do
    {:noreply, push_patch(socket, to: calendar_path(socket, view: view))}
  end

  def handle_event("toggle_kind", %{"kind" => kind}, socket) do
    kinds =
      if kind in socket.assigns.date_kinds do
        List.delete(socket.assigns.date_kinds, kind)
      else
        socket.assigns.date_kinds ++ [kind]
      end

    kinds = if kinds == [], do: ["document_date"], else: kinds
    {:noreply, push_patch(socket, to: calendar_path(socket, kinds: kinds))}
  end

  def handle_event("prev", _, socket) do
    cursor = shift_cursor(socket.assigns.cursor, socket.assigns.view, -1)
    {:noreply, assign(socket, cursor: cursor) |> load_events()}
  end

  def handle_event("next", _, socket) do
    cursor = shift_cursor(socket.assigns.cursor, socket.assigns.view, 1)
    {:noreply, assign(socket, cursor: cursor) |> load_events()}
  end

  def handle_event("today", _, socket) do
    {:noreply, assign(socket, cursor: LocalTime.today()) |> load_events()}
  end

  def handle_event("open_note", %{"id" => id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/admin/notingen/dosyalar?note=#{id}")}
  end

  def handle_event("new_for_day", %{"day" => day}, socket) do
    user_id = socket.assigns.current_scope.user.id
    {:ok, date} = Date.from_iso8601(day)

    {:ok, note} =
      Notes.create_note(user_id, %{
        "title" => "Not #{Calendar.strftime(date, "%d.%m")}",
        "document_date" => date,
        "body" => "",
        "storage_targets" => Notes.get_settings(user_id).default_targets
      })

    {:noreply, push_navigate(socket, to: ~p"/admin/notingen/dosyalar?note=#{note.id}")}
  end

  defp load_events(socket) do
    user_id = socket.assigns.current_scope.user.id
    {from, to} = range_for(socket.assigns.cursor, socket.assigns.view)

    events =
      Notes.calendar_events(user_id,
        date_kinds: socket.assigns.date_kinds,
        from: from,
        to: to
      )

    assign(socket, events: events, range_from: from, range_to: to)
  end

  defp range_for(%Date{} = cursor, "day") do
    start =
      DateTime.new!(cursor, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-LocalTime.offset_seconds(), :second)

    {start, DateTime.add(start, 86_400, :second)}
  end

  defp range_for(%Date{} = cursor, "week") do
    start_day = Date.beginning_of_week(cursor, :monday)

    start =
      DateTime.new!(start_day, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-LocalTime.offset_seconds(), :second)

    {start, DateTime.add(start, 7 * 86_400, :second)}
  end

  defp range_for(%Date{} = cursor, _) do
    start_day = Date.beginning_of_month(cursor)
    end_day = Date.end_of_month(cursor) |> Date.add(1)

    start =
      DateTime.new!(start_day, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-LocalTime.offset_seconds(), :second)

    stop =
      DateTime.new!(end_day, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-LocalTime.offset_seconds(), :second)

    {start, stop}
  end

  defp shift_cursor(cursor, "day", n), do: Date.add(cursor, n)
  defp shift_cursor(cursor, "week", n), do: Date.add(cursor, n * 7)

  defp shift_cursor(cursor, _, n),
    do: cursor |> Date.beginning_of_month() |> Date.add(n * 32) |> Date.beginning_of_month()

  defp maybe_assign_view(socket, nil), do: socket

  defp maybe_assign_view(socket, view) when view in ~w(day week month agenda),
    do: assign(socket, view: view)

  defp maybe_assign_view(socket, _), do: socket

  defp maybe_assign_kinds(socket, nil), do: socket

  defp maybe_assign_kinds(socket, kinds) when is_binary(kinds) do
    list = kinds |> String.split(",", trim: true) |> Enum.filter(&(&1 in Dates.date_kinds()))
    assign(socket, date_kinds: if(list == [], do: socket.assigns.date_kinds, else: list))
  end

  defp maybe_assign_kinds(socket, _), do: socket

  defp maybe_select_note(socket, nil), do: socket

  defp maybe_select_note(socket, id) do
    note = Notes.get_note(socket.assigns.current_scope.user.id, id)
    assign(socket, selected_note: note)
  end

  defp calendar_path(socket, opts) do
    view = Keyword.get(opts, :view, socket.assigns.view)
    kinds = Keyword.get(opts, :kinds, socket.assigns.date_kinds) |> Enum.join(",")
    ~p"/admin/notingen/takvim?view=#{view}&kinds=#{kinds}"
  end

  defp month_days(%Date{} = cursor) do
    first = Date.beginning_of_month(cursor)
    start = Date.beginning_of_week(first, :monday)
    last = Date.end_of_month(cursor)
    stop = Date.end_of_week(last, :monday)

    Enum.map(0..Date.diff(stop, start), &Date.add(start, &1))
  end

  defp events_on_day(events, %Date{} = day) do
    Enum.filter(events, fn e ->
      LocalTime.today_for_dt(e.at) == day
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="notingen"
      title={gettext("Calendar")}
      show_fab={false}
      compact_header={true}
    >
      <div id="notingen-calendar" class="space-y-3">
        <div class="flex flex-wrap items-center gap-2">
          <button type="button" class="btn btn-ghost btn-sm" phx-click="prev" id="cal-prev">‹</button>
          <button type="button" class="btn btn-ghost btn-sm" phx-click="today" id="cal-today">
            Bugün
          </button>
          <button type="button" class="btn btn-ghost btn-sm" phx-click="next" id="cal-next">›</button>
          <h2 class="font-semibold flex-1" id="cal-title">
            {Calendar.strftime(@cursor, "%B %Y")}
          </h2>
          <%= for v <- ~w(month week day agenda) do %>
            <button
              type="button"
              id={"cal-view-#{v}"}
              phx-click="set_view"
              phx-value-view={v}
              class={["btn btn-xs", @view == v && "btn-primary", @view != v && "btn-ghost"]}
            >
              {v}
            </button>
          <% end %>
        </div>

        <div class="flex flex-wrap gap-2 text-xs" id="cal-kind-filters">
          <%= for kind <- Dates.date_kinds() do %>
            <button
              type="button"
              id={"cal-kind-#{kind}"}
              phx-click="toggle_kind"
              phx-value-kind={kind}
              class={[
                "btn btn-xs",
                kind in @date_kinds && "btn-primary",
                kind not in @date_kinds && "btn-ghost"
              ]}
            >
              <span style={"color: #{Dates.color(kind)}"}>●</span>
              {Dates.label(kind)}
            </button>
          <% end %>
        </div>

        <p class="text-xs opacity-60">
          Aynı not birden fazla tarihte görünebilir; tek kayıt. Kayıt tarihi sürüklenerek değişmez.
          Yeni notta yalnızca belge tarihi otomatik dolar.
        </p>

        <%= if @view == "month" do %>
          <div id="cal-month-grid" class="grid grid-cols-7 gap-1 text-xs">
            <%= for dow <- ~w(Pt Sa Ça Pe Cu Ct Pz) do %>
              <div class="opacity-50 text-center py-1">{dow}</div>
            <% end %>
            <%= for day <- month_days(@cursor) do %>
              <div
                class={[
                  "min-h-20 rounded-lg border border-base-300/40 p-1",
                  day.month != @cursor.month && "opacity-40",
                  day == LocalTime.today() && "ring-1 ring-primary"
                ]}
                id={"cal-day-#{Date.to_iso8601(day)}"}
              >
                <div class="flex items-center justify-between">
                  <span>{day.day}</span>
                  <button
                    type="button"
                    class="btn btn-ghost btn-xs px-1"
                    phx-click="new_for_day"
                    phx-value-day={Date.to_iso8601(day)}
                    id={"cal-new-#{Date.to_iso8601(day)}"}
                  >
                    ＋
                  </button>
                </div>
                <ul class="mt-1 space-y-0.5">
                  <%= for ev <- events_on_day(@events, day) |> Enum.take(4) do %>
                    <li>
                      <button
                        type="button"
                        class="w-full truncate text-left rounded px-1"
                        style={"background: #{ev.color}22; border-left: 3px solid #{ev.color}"}
                        phx-click="open_note"
                        phx-value-id={ev.note_id}
                        id={"cal-ev-#{ev.note_id}-#{ev.date_kind}-#{Date.to_iso8601(day)}"}
                      >
                        {ev.title}
                      </button>
                    </li>
                  <% end %>
                </ul>
              </div>
            <% end %>
          </div>
        <% else %>
          <ul id="cal-agenda" class="space-y-2">
            <%= for ev <- @events do %>
              <li class="rounded-xl border border-base-300/50 p-3 flex gap-3 items-start">
                <span class="mt-1" style={"color: #{ev.color}"}>●</span>
                <div class="min-w-0 flex-1">
                  <button
                    type="button"
                    class="font-medium text-left"
                    phx-click="open_note"
                    phx-value-id={ev.note_id}
                    id={"agenda-#{ev.note_id}-#{ev.date_kind}-#{ev.at}"}
                  >
                    {ev.title}
                  </button>
                  <p class="text-xs opacity-60">
                    {Dates.label(ev.date_kind)} · {LocalTime.format(ev.at)}
                    <%= if ev.overdue? do %>
                      · gecikmiş
                    <% end %>
                  </p>
                </div>
              </li>
            <% end %>
          </ul>
        <% end %>

        <.link navigate={~p"/admin/notingen/dosyalar"} class="btn btn-ghost btn-sm">← Dosyalar</.link>
      </div>
    </MobileShell.shell>
    """
  end
end
