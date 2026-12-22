defmodule EAnyPanelWeb.ActivitiesLive do
  @moduledoc "SAP consultant Bugün screen: tickets, minutes by customer, open work."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Hub, LocalTime}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if EAnyPanel.Accounts.personal_workspace?(user) do
      today = LocalTime.today()

      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "Bugün",
         # selected day for the main day list (defaults to calendar today)
         today: today,
         real_today: today,
         month: LocalTime.current_month(),
         scope_view: "day",
         day_picker_open?: false,
         query: "",
         customers: Hub.customer_names(user.id),
         form: blank_form(today),
         form_open?: false,
         quick_line: "",
         edit_id: nil
       )
       |> load()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
       |> redirect(to: "/admin/dashboard")}
    end
  end

  def handle_event("search", %{"q" => query}, socket) do
    {:noreply, socket |> assign(:query, query) |> load()}
  end

  def handle_event("set_month", %{"month" => month}, socket) do
    day =
      case Date.from_iso8601(month <> "-01") do
        {:ok, first} -> clamp_day_to_month(socket.assigns.today, first)
        _ -> socket.assigns.today
      end

    {:noreply,
     socket
     |> assign(month: month, today: day, form: blank_form(day))
     |> load()}
  end

  def handle_event("toggle_day_picker", _, socket) do
    {:noreply, assign(socket, day_picker_open?: !socket.assigns.day_picker_open?)}
  end

  def handle_event("close_day_picker", _, socket) do
    {:noreply, assign(socket, day_picker_open?: false)}
  end

  def handle_event("set_scope_view", %{"view" => view}, socket) when view in ~w(day month) do
    {:noreply,
     socket
     |> assign(
       scope_view: view,
       day_picker_open?: view == "month" or socket.assigns.day_picker_open?
     )
     |> load()}
  end

  def handle_event("select_day", %{"day" => day}, socket) do
    case Date.from_iso8601(day) do
      {:ok, date} ->
        month = date |> Date.to_iso8601() |> String.slice(0, 7)

        {:noreply,
         socket
         |> assign(
           today: date,
           month: month,
           scope_view: "day",
           day_picker_open?: false,
           form: blank_form(date),
           edit_id: nil,
           form_open?: false
         )
         |> load()}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("shift_day", %{"dir" => dir}, socket) do
    delta = if dir == "prev", do: -1, else: 1
    date = Date.add(socket.assigns.today, delta)
    month = date |> Date.to_iso8601() |> String.slice(0, 7)

    {:noreply,
     socket
     |> assign(today: date, month: month, scope_view: "day", form: blank_form(date))
     |> load()}
  end

  def handle_event("goto_real_today", _, socket) do
    today = LocalTime.today()
    month = LocalTime.current_month()

    {:noreply,
     socket
     |> assign(
       today: today,
       real_today: today,
       month: month,
       scope_view: "day",
       day_picker_open?: false,
       form: blank_form(today)
     )
     |> load()}
  end

  def handle_event("picker_prev_month", _, socket) do
    {:noreply, shift_picker_month(socket, -1)}
  end

  def handle_event("picker_next_month", _, socket) do
    {:noreply, shift_picker_month(socket, 1)}
  end

  def handle_event("validate", %{"activity" => params}, socket) do
    {:noreply, assign(socket, form: to_form(params, as: :activity))}
  end

  def handle_event("save", %{"activity" => params}, socket) do
    user_id = socket.assigns.current_user.id
    attrs = normalize_attrs(params)

    result =
      case socket.assigns.edit_id do
        nil -> Hub.save(user_id, nil, attrs)
        id -> Hub.save(user_id, id, attrs)
      end

    case result do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(
           form: blank_form(socket.assigns.today),
           edit_id: nil,
           form_open?: false,
           quick_line: ""
         )
         |> put_flash(:info, "Aktivite kaydedildi.")
         |> load()}

      {:error, changeset} ->
        {:noreply,
         socket
         |> assign(
           form: to_form(changeset_to_params(changeset), as: :activity),
           form_open?: true
         )
         |> put_flash(:error, "Kaydedilemedi. Müşteri, başlık ve tarih gerekli.")}
    end
  end

  def handle_event("quick_save", %{"quick" => %{"line" => line}}, socket) do
    attrs = Hub.parse_quick_activity(line || "", socket.assigns.today)

    case Hub.save(socket.assigns.current_user.id, nil, attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(
           quick_line: "",
           form: blank_form(socket.assigns.today),
           form_open?: false,
           edit_id: nil
         )
         |> put_flash(:info, "Hızlı aktivite eklendi.")
         |> load()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Hızlı satır kaydedilemedi.")}
    end
  end

  def handle_event("toggle_form", _, socket) do
    open? = !socket.assigns.form_open?

    {:noreply,
     assign(socket,
       form_open?: open?,
       edit_id: if(open?, do: socket.assigns.edit_id, else: nil),
       form: if(open?, do: socket.assigns.form, else: blank_form(socket.assigns.today))
     )}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    entry = Hub.get!(socket.assigns.current_user.id, id)

    {:noreply,
     assign(socket,
       edit_id: entry.id,
       form_open?: true,
       form: to_form(entry_to_params(entry), as: :activity)
     )}
  end

  def handle_event("cancel_edit", _, socket) do
    {:noreply,
     assign(socket,
       edit_id: nil,
       form_open?: false,
       form: blank_form(socket.assigns.today)
     )}
  end

  def handle_event("mark_done", %{"id" => id}, socket) do
    entry = Hub.get!(socket.assigns.current_user.id, id)

    {:ok, _} =
      Hub.save(socket.assigns.current_user.id, entry.id, %{
        "status" => "done",
        "kind" => "activity",
        "title" => entry.title,
        "category" => entry.category,
        "work_date" => entry.work_date && Date.to_iso8601(entry.work_date),
        "minutes" => entry.minutes,
        "ticket_no" => entry.ticket_no,
        "transport_no" => entry.transport_no,
        "sap_module" => entry.sap_module,
        "billable" => entry.billable
      })

    {:noreply, socket |> put_flash(:info, "İş tamamlandı.") |> load()}
  end

  def handle_event("delete", %{"id" => id}, socket) do
    {:ok, _} = Hub.delete(socket.assigns.current_user.id, id)

    {:noreply,
     socket
     |> assign(edit_id: nil, form: blank_form(socket.assigns.today))
     |> put_flash(:info, "Silindi.")
     |> load()}
  end

  defp shift_picker_month(socket, n) do
    {:ok, first} = Date.from_iso8601(socket.assigns.month <> "-01")
    next = first |> Date.add(n * 32) |> Date.beginning_of_month()
    month = next |> Date.to_iso8601() |> String.slice(0, 7)
    day = clamp_day_to_month(socket.assigns.today, next)

    socket
    |> assign(month: month, today: day)
    |> load()
  end

  defp clamp_day_to_month(%Date{} = day, %Date{} = month_first) do
    last = Date.end_of_month(month_first)
    desired = %{day | year: month_first.year, month: month_first.month}

    cond do
      desired.day > last.day -> last
      true -> desired
    end
  end

  defp load(socket) do
    user_id = socket.assigns.current_user.id
    today = socket.assigns.today
    month = socket.assigns.month
    query = socket.assigns.query

    today_rows = Hub.activities_on(user_id, today)
    month_rows = Hub.list(user_id, "activity", query, month)
    open_rows = Hub.open_tickets(user_id)
    day_minutes_map = month_day_minutes(month_rows)

    socket
    |> assign(
      today_rows: today_rows,
      today_totals: Hub.totals(today_rows),
      today_minutes: Enum.sum(Enum.map(today_rows, & &1.minutes)),
      month_rows: month_rows,
      month_totals: Hub.totals(month_rows),
      month_minutes: Enum.sum(Enum.map(month_rows, & &1.minutes)),
      day_minutes_map: day_minutes_map,
      calendar_days: month_calendar_days(month),
      open_rows: open_rows,
      customers: Hub.customer_names(user_id)
    )
  end

  defp month_day_minutes(rows) do
    Enum.reduce(rows, %{}, fn row, acc ->
      case row.work_date do
        %Date{} = d -> Map.update(acc, d, row.minutes || 0, &(&1 + (row.minutes || 0)))
        _ -> acc
      end
    end)
  end

  defp month_calendar_days(month) when is_binary(month) do
    case Date.from_iso8601(month <> "-01") do
      {:ok, first} ->
        start = Date.beginning_of_week(first, :monday)
        last = Date.end_of_month(first)
        stop = Date.end_of_week(last, :monday)
        Enum.map(0..Date.diff(stop, start), &Date.add(start, &1))

      _ ->
        []
    end
  end

  defp blank_form(%Date{} = day) do
    to_form(
      %{
        "title" => "",
        "category" => "",
        "work_date" => Date.to_iso8601(day),
        "hours" => "1",
        "status" => "open",
        "ticket_no" => "",
        "transport_no" => "",
        "sap_module" => "",
        "billable" => "true",
        "body" => ""
      },
      as: :activity
    )
  end

  defp entry_to_params(entry) do
    %{
      "title" => entry.title || "",
      "category" => entry.category || "",
      "work_date" => (entry.work_date && Date.to_iso8601(entry.work_date)) || "",
      "hours" => minutes_to_hours_string(entry.minutes || 0),
      "status" => entry.status || "open",
      "ticket_no" => entry.ticket_no || "",
      "transport_no" => entry.transport_no || "",
      "sap_module" => entry.sap_module || "",
      "billable" => if(entry.billable == false, do: "false", else: "true"),
      "body" => entry.body || ""
    }
  end

  defp normalize_attrs(params) do
    billable =
      case Map.get(params, "billable") do
        "false" -> false
        false -> false
        _ -> true
      end

    %{
      "kind" => "activity",
      "title" => String.trim(Map.get(params, "title", "")),
      "category" => String.trim(Map.get(params, "category", "")),
      "work_date" => Map.get(params, "work_date"),
      "minutes" => parse_duration_minutes(params),
      "status" => Map.get(params, "status", "open"),
      "ticket_no" => blank_to_nil(Map.get(params, "ticket_no")),
      "transport_no" => blank_to_nil(Map.get(params, "transport_no")),
      "sap_module" => blank_to_nil(Map.get(params, "sap_module")),
      "billable" => billable,
      "body" => Map.get(params, "body", "")
    }
  end

  # Form is hour-first. 8 saat = 1 gün (workday). Also accepts "1g" / "1 gün" in hours field.
  defp parse_duration_minutes(params) do
    raw =
      params
      |> Map.get("hours", Map.get(params, "minutes", "0"))
      |> to_string()
      |> String.trim()
      |> String.downcase()

    minutes =
      cond do
        match = Regex.run(~r/^(\d+(?:[.,]\d+)?)\s*(?:g|gün|gun|d|day)$/u, raw) ->
          {n, _} =
            match
            |> Enum.at(1)
            |> String.replace(",", ".")
            |> Float.parse()

          round(n * Hub.workday_minutes())

        match = Regex.run(~r/^(\d+(?:[.,]\d+)?)\s*(?:sa|saat|h)?$/u, raw) ->
          {n, _} =
            match
            |> Enum.at(1)
            |> String.replace(",", ".")
            |> Float.parse()

          round(n * 60)

        match = Regex.run(~r/^(\d+)\s*(?:dk|m)$/u, raw) ->
          String.to_integer(Enum.at(match, 1))

        true ->
          case Float.parse(String.replace(raw, ",", ".")) do
            {n, _} -> round(n * 60)
            :error -> 0
          end
      end

    max(0, min(minutes, 10_080))
  end

  defp minutes_to_hours_string(minutes) when is_integer(minutes) do
    hours = minutes / 60

    if hours == trunc(hours) do
      Integer.to_string(trunc(hours))
    else
      :erlang.float_to_binary(hours * 1.0, decimals: 2)
      |> String.trim_trailing("0")
      |> String.trim_trailing(".")
    end
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v), do: String.trim(v)

  defp changeset_to_params(changeset) do
    data = Ecto.Changeset.apply_changes(changeset)

    %{
      "title" => data.title || "",
      "category" => data.category || "",
      "work_date" => (data.work_date && Date.to_iso8601(data.work_date)) || "",
      "hours" => minutes_to_hours_string(data.minutes || 0),
      "status" => data.status || "open",
      "ticket_no" => data.ticket_no || "",
      "transport_no" => data.transport_no || "",
      "sap_module" => data.sap_module || "",
      "billable" => if(data.billable == false, do: "false", else: "true"),
      "body" => data.body || ""
    }
  end

  defp format_hours(minutes) when is_integer(minutes) do
    workday = Hub.workday_minutes()
    days = div(minutes, workday)
    rest = rem(minutes, workday)
    h = div(rest, 60)
    m = rem(rest, 60)

    parts =
      []
      |> then(fn acc -> if days > 0, do: acc ++ ["#{days}g"], else: acc end)
      |> then(fn acc -> if h > 0, do: acc ++ ["#{h}sa"], else: acc end)
      |> then(fn acc -> if m > 0, do: acc ++ ["#{m}dk"], else: acc end)

    case parts do
      [] -> "0sa"
      list -> Enum.join(list, " ")
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="work"
      title="Bugün"
      show_fab={false}
      compact_header={true}
    >
      <section id="today-summary" class="ntg-today mb-5 overflow-x-hidden">
        <div class="flex items-end justify-between gap-3">
          <div class="min-w-0">
            <div class="flex items-center gap-1">
              <button
                type="button"
                id="shift-day-prev"
                class="btn btn-ghost btn-xs px-1"
                phx-click="shift_day"
                phx-value-dir="prev"
                aria-label="Önceki gün"
              >
                ‹
              </button>
              <button
                type="button"
                id="today-date-button"
                class="ntg-kicker text-left hover:underline underline-offset-2"
                phx-click="toggle_day_picker"
                aria-expanded={to_string(@day_picker_open?)}
                aria-controls="day-picker-panel"
              >
                {Calendar.strftime(@today, "%d.%m.%Y")}
                <span class="ml-1 opacity-50">▾</span>
              </button>
              <button
                type="button"
                id="shift-day-next"
                class="btn btn-ghost btn-xs px-1"
                phx-click="shift_day"
                phx-value-dir="next"
                aria-label="Sonraki gün"
              >
                ›
              </button>
              <%= if @today != @real_today do %>
                <button
                  type="button"
                  id="goto-real-today"
                  class="btn btn-ghost btn-xs"
                  phx-click="goto_real_today"
                >
                  Bugün
                </button>
              <% end %>
            </div>
            <p id="today-minutes-total" class="ntg-hero-metric">
              {if @scope_view == "month",
                do: format_hours(@month_minutes),
                else: format_hours(@today_minutes)}
            </p>
            <p class="mt-1 text-sm opacity-60">
              <%= if @scope_view == "month" do %>
                Ay · {@month} · müşteri bazlı
              <% else %>
                {if @today == @real_today, do: "Bugün", else: Calendar.strftime(@today, "%A")} · müşteri bazlı
              <% end %>
            </p>
          </div>
          <div class="shrink-0 flex flex-col items-end gap-2">
            <div id="scope-view-toggle" class="btn-group">
              <button
                type="button"
                id="scope-view-day"
                phx-click="set_scope_view"
                phx-value-view="day"
                class={[
                  "btn btn-xs",
                  @scope_view == "day" && "btn-primary",
                  @scope_view != "day" && "btn-ghost"
                ]}
              >
                Gün
              </button>
              <button
                type="button"
                id="scope-view-month"
                phx-click="set_scope_view"
                phx-value-view="month"
                class={[
                  "btn btn-xs",
                  @scope_view == "month" && "btn-primary",
                  @scope_view != "month" && "btn-ghost"
                ]}
              >
                Ay
              </button>
            </div>
            <form id="month-filter" phx-change="set_month" class="shrink-0">
              <input
                type="month"
                name="month"
                value={@month}
                class="ntg-month-input"
                aria-label="Ay filtresi"
              />
            </form>
          </div>
        </div>

        <%= if @day_picker_open? or @scope_view == "month" do %>
          <div
            id="day-picker-panel"
            class="mt-4 rounded-2xl border border-base-300/50 bg-base-100/60 p-3"
          >
            <div class="mb-2 flex items-center justify-between gap-2">
              <button
                type="button"
                id="picker-prev-month"
                class="btn btn-ghost btn-xs"
                phx-click="picker_prev_month"
              >
                ‹
              </button>
              <p class="text-sm font-medium" id="picker-month-label">
                {Calendar.strftime(@today, "%B %Y")}
              </p>
              <button
                type="button"
                id="picker-next-month"
                class="btn btn-ghost btn-xs"
                phx-click="picker_next_month"
              >
                ›
              </button>
            </div>
            <div class="grid grid-cols-7 gap-1 text-center text-[11px] opacity-60 mb-1">
              <%= for dow <- ~w(Pt Sa Ça Pe Cu Ct Pz) do %>
                <div>{dow}</div>
              <% end %>
            </div>
            <div id="day-picker-grid" class="grid grid-cols-7 gap-1">
              <%= for day <- @calendar_days do %>
                <button
                  type="button"
                  id={"pick-day-#{Date.to_iso8601(day)}"}
                  phx-click="select_day"
                  phx-value-day={Date.to_iso8601(day)}
                  class={[
                    "min-h-11 rounded-lg px-1 py-1 text-sm leading-tight",
                    day.month != @today.month && "opacity-35",
                    day == @today && @scope_view == "day" && "bg-primary text-primary-content",
                    day == @real_today && day != @today && "ring-1 ring-primary/60",
                    day != @today && "hover:bg-base-200"
                  ]}
                >
                  <span class="block font-medium">{day.day}</span>
                  <%= if mins = @day_minutes_map[day] do %>
                    <span class="block text-[10px] opacity-70">{format_hours(mins)}</span>
                  <% end %>
                </button>
              <% end %>
            </div>
            <%= if @day_picker_open? and @scope_view == "day" do %>
              <button
                type="button"
                id="close-day-picker"
                class="btn btn-ghost btn-xs mt-2"
                phx-click="close_day_picker"
              >
                Kapat
              </button>
            <% end %>
          </div>
        <% end %>

        <div
          id="today-customer-totals"
          class="mt-4 flex gap-2 overflow-x-auto pb-1 [-ms-overflow-style:none] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden"
        >
          <div
            :for={row <- if(@scope_view == "month", do: @month_totals, else: @today_totals)}
            class="ntg-customer-chip"
          >
            <p class="truncate text-sm font-medium">{row.name}</p>
            <p class="text-xs opacity-70">{format_hours(row.minutes)} · {row.count}</p>
          </div>
          <p
            :if={if(@scope_view == "month", do: @month_totals, else: @today_totals) == []}
            class="text-sm opacity-60"
          >
            Henüz kayıt yok - aşağıya yaz.
          </p>
        </div>
      </section>

      <section id="quick-activity" class="ntg-composer mb-4">
        <form id="quick-activity-form" phx-submit="quick_save" class="flex flex-col gap-2">
          <label class="ntg-kicker" for="quick-line-input">Hızlı satır</label>
          <div class="flex gap-2">
            <input
              id="quick-line-input"
              type="text"
              name="quick[line]"
              value={@quick_line}
              class="ntg-composer-input"
              placeholder="8 saat / 1 gün, Köksan, talep 4512 FI"
              aria-label="Hızlı aktivite satırı"
            />
            <button id="quick-activity-submit" type="submit" class="btn btn-primary min-h-11 shrink-0">
              Ekle
            </button>
          </div>
          <p class="text-xs opacity-55">Süre saatten: <strong>8 saat = 1 gün</strong></p>
        </form>
        <button
          id="toggle-activity-form"
          type="button"
          class="ntg-text-btn mt-2"
          phx-click="toggle_form"
        >
          {if @form_open?, do: "Formu gizle", else: "Detaylı ticket formu"}
        </button>
      </section>

      <section
        :if={@form_open?}
        id="activity-form-panel"
        class="ntg-composer mb-4"
      >
        <div class="mb-2 flex items-center justify-between gap-2">
          <h2 class="text-sm font-semibold">
            {if @edit_id, do: "İşi düzenle", else: "Ticket / aktivite"}
          </h2>
          <button
            id="cancel-edit-activity"
            type="button"
            class="btn btn-ghost btn-sm"
            phx-click="cancel_edit"
          >
            Vazgeç
          </button>
        </div>

        <.form
          for={@form}
          id="activity-form"
          phx-change="validate"
          phx-submit="save"
          class="grid grid-cols-1 gap-2 sm:grid-cols-2"
        >
          <.input field={@form[:category]} type="text" label="Müşteri" list="customer-options" />
          <datalist id="customer-options">
            <option :for={name <- @customers} value={name} />
          </datalist>
          <.input field={@form[:title]} type="text" label="Başlık" />
          <.input field={@form[:ticket_no]} type="text" label="Talep / ticket no" />
          <.input field={@form[:transport_no]} type="text" label="Transport" />
          <.input field={@form[:sap_module]} type="text" label="Modül" placeholder="FI / RE-FX" />
          <.input field={@form[:work_date]} type="date" label="Tarih" />
          <div>
            <.input
              field={@form[:hours]}
              type="text"
              inputmode="decimal"
              label="Saat"
              placeholder="8 veya 1g"
            />
            <p class="mt-1 text-xs opacity-55">8 saat = 1 gün · 1g de yazılabilir</p>
          </div>
          <.input
            field={@form[:status]}
            type="select"
            label="Durum"
            options={[
              {"Açık", "open"},
              {"Bekliyor", "waiting"},
              {"Bitti", "done"}
            ]}
          />
          <.input
            field={@form[:billable]}
            type="select"
            label="Faturalanabilir"
            options={[
              {"Evet", "true"},
              {"Hayır", "false"}
            ]}
          />
          <div class="sm:col-span-2">
            <.input field={@form[:body]} type="textarea" label="Özet" />
          </div>
          <div class="sm:col-span-2">
            <button id="activity-save" type="submit" class="btn btn-primary min-h-11 w-full">
              Kaydet
            </button>
          </div>
        </.form>
      </section>

      <section id="open-tickets" class="mb-4">
        <h2 class="mb-2 text-sm font-semibold">Açık işler</h2>
        <div class="flex flex-col gap-2">
          <article
            :for={row <- @open_rows}
            id={"open-ticket-#{row.id}"}
            class="rounded-2xl border border-base-300 bg-base-100 p-3"
          >
            <div class="flex items-start justify-between gap-2">
              <div class="min-w-0">
                <p class="truncate font-medium">{row.title}</p>
                <p class="truncate text-xs opacity-70">
                  {row.category}
                  <%= if row.ticket_no do %>
                    · #{row.ticket_no}
                  <% end %>
                  <%= if row.sap_module do %>
                    · {row.sap_module}
                  <% end %>
                  · {format_hours(row.minutes || 0)}
                </p>
              </div>
              <div class="flex shrink-0 gap-1">
                <button
                  id={"edit-open-#{row.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click="edit"
                  phx-value-id={row.id}
                >
                  Düzenle
                </button>
                <button
                  id={"done-open-#{row.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click="mark_done"
                  phx-value-id={row.id}
                >
                  Bitti
                </button>
              </div>
            </div>
          </article>
          <p :if={@open_rows == []} id="open-tickets-empty" class="text-sm opacity-60">
            Açık ticket yok.
          </p>
        </div>
      </section>

      <section id="month-report">
        <div class="mb-2 flex items-center justify-between gap-2">
          <h2 class="text-sm font-semibold">Ay özeti · {@month}</h2>
          <form id="activity-search" phx-change="search" class="min-w-0 flex-1 max-w-[12rem]">
            <input
              type="search"
              name="q"
              value={@query}
              class="input input-bordered input-sm min-h-11 w-full"
              placeholder="Ara"
              aria-label="Aktivite ara"
            />
          </form>
        </div>

        <div id="month-customer-totals" class="mb-3 grid gap-2 sm:grid-cols-2">
          <div
            :for={row <- @month_totals}
            class="rounded-xl border border-base-300 px-3 py-2"
          >
            <p class="font-medium">{row.name}</p>
            <p class="text-xs opacity-70">
              {format_hours(row.minutes)} · {row.count} · açık {row.open}
            </p>
          </div>
        </div>

        <div id="month-activity-list" class="flex flex-col gap-2">
          <article
            :for={row <- @month_rows}
            id={"activity-#{row.id}"}
            class="rounded-2xl border border-base-300 bg-base-100 p-3"
          >
            <div class="flex items-start justify-between gap-2">
              <div class="min-w-0">
                <p class="truncate font-medium">{row.title}</p>
                <p class="truncate text-xs opacity-70">
                  {row.work_date && Calendar.strftime(row.work_date, "%d.%m")} · {row.category}
                  <%= if row.ticket_no do %>
                    · #{row.ticket_no}
                  <% end %>
                  · {format_hours(row.minutes || 0)} · {row.status}
                </p>
              </div>
              <div class="flex shrink-0 gap-1">
                <button
                  id={"edit-activity-#{row.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click="edit"
                  phx-value-id={row.id}
                >
                  Düzenle
                </button>
                <button
                  id={"delete-activity-#{row.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs text-error"
                  phx-click="delete"
                  phx-value-id={row.id}
                  data-confirm="Silinsin mi?"
                >
                  Sil
                </button>
              </div>
            </div>
          </article>
          <p :if={@month_rows == []} class="text-sm opacity-60">Bu ayda kayıt yok.</p>
        </div>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
