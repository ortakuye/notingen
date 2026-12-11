defmodule EAnyPanelWeb.RemindersLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{LocalTime, Reminders}
  alias EAnyPanel.Reminders.Reminder

  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, "reminders:#{socket.assigns.current_user.id}")
    end

    {:ok,
     socket
     |> assign(:page_title, "Anımsatıcılar")
     |> assign(:editing_id, nil)
     |> assign(:form, blank_form())
     |> reload()}
  end

  def handle_info({:reminder_due, _id, title}, socket) do
    {:noreply, socket |> put_flash(:info, "Anımsatıcı: #{title}") |> reload()}
  end

  def handle_event("validate", %{"reminder" => attrs}, socket) do
    form =
      %Reminder{}
      |> Reminder.changeset(attrs)
      |> Map.put(:action, :validate)
      |> to_form(as: :reminder)

    {:noreply, assign(socket, form: form)}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    case Reminders.get(socket.assigns.current_user.id, id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Anımsatıcı bulunamadı.")}

      reminder ->
        form =
          to_form(
            %{
              "title" => reminder.title,
              "body" => reminder.body || "",
              "due_at" => LocalTime.to_istanbul_input(reminder.due_at),
              "recurrence" => reminder.recurrence
            },
            as: :reminder
          )

        {:noreply, assign(socket, editing_id: reminder.id, form: form)}
    end
  end

  def handle_event("cancel_edit", _, socket) do
    {:noreply, assign(socket, editing_id: nil, form: blank_form())}
  end

  def handle_event("save", %{"reminder" => attrs}, socket) do
    attrs = put_utc_due_at(attrs)
    user_id = socket.assigns.current_user.id

    result =
      case socket.assigns.editing_id do
        nil -> Reminders.create(user_id, attrs)
        id -> Reminders.update(user_id, id, attrs)
      end

    case result do
      {:ok, _} ->
        message =
          if socket.assigns.editing_id, do: "Anımsatıcı güncellendi.", else: "Anımsatıcı eklendi."

        {:noreply,
         socket
         |> assign(editing_id: nil, form: blank_form())
         |> put_flash(:info, message)
         |> reload()}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> assign(editing_id: nil, form: blank_form())
         |> put_flash(:error, "Anımsatıcı bulunamadı.")
         |> reload()}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :reminder))}
    end
  end

  def handle_event("done", %{"id" => id}, socket) do
    Reminders.mark_done(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  def handle_event("delete", %{"id" => id}, socket) do
    Reminders.delete(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  defp blank_form do
    to_form(Reminder.changeset(%Reminder{recurrence: "none"}, %{}), as: :reminder)
  end

  defp put_utc_due_at(attrs) do
    case LocalTime.from_istanbul_input(attrs["due_at"]) do
      {:ok, utc} -> Map.put(attrs, "due_at", utc)
      :error -> attrs
    end
  end

  defp reload(socket) do
    user_id = socket.assigns.current_user.id
    open = Reminders.list_open(user_id)
    due = Reminders.due(user_id)

    socket
    |> assign(due_count: length(due), due_titles: Enum.map(due, & &1.title))
    |> stream(:open_reminders, open, reset: true)
    |> stream(:done_reminders, Reminders.list_done(user_id), reset: true)
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="reminders" title="Anımsatıcılar">
      <p class="mb-4 text-sm opacity-70">
        Vadesi gelenler bu sayfada görünür. Zamanlayıcı uygulamayı açık tutmadan da kontrol eder.
        E-posta ve web push için <code>REMINDER_WEBHOOK_URL</code> bırakıldı.
      </p>
      <div id="due-reminders" class="mb-4 rounded-xl border border-warning/40 bg-base-100 p-4">
        <p class="font-medium">Vadesi gelen: {@due_count}</p>
        <ul class="mt-2 list-disc pl-5">
          <li :for={title <- @due_titles}>{title}</li>
        </ul>
      </div>
      <.form
        for={@form}
        id="reminder-form"
        phx-change="validate"
        phx-submit="save"
        class="mb-6 grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4"
      >
        <.input field={@form[:title]} label="Başlık" required />
        <.input field={@form[:due_at]} type="datetime-local" label="Zaman (Türkiye)" required />
        <.input
          field={@form[:recurrence]}
          type="select"
          label="Tekrar"
          options={[
            {"Tek sefer", "none"},
            {"Her gün", "daily"},
            {"Her hafta", "weekly"},
            {"Her ay", "monthly"}
          ]}
        />
        <.input field={@form[:body]} type="textarea" label="Not" />
        <div class="flex flex-wrap gap-2">
          <button class="btn btn-primary w-fit" type="submit">
            {if @editing_id, do: "Güncelle", else: "Ekle"}
          </button>
          <button
            :if={@editing_id}
            id="cancel-reminder-edit"
            class="btn"
            type="button"
            phx-click="cancel_edit"
          >
            Vazgeç
          </button>
        </div>
      </.form>
      <div id="reminders" phx-update="stream" class="grid gap-3">
        <div
          id="reminders-empty"
          class="hidden only:block rounded-xl border border-dashed border-base-300 p-6 text-center opacity-70"
        >
          Açık anımsatıcı yok.
        </div>
        <article
          :for={{dom_id, reminder} <- @streams.open_reminders}
          id={dom_id}
          class="rounded-xl border border-base-300 bg-base-100 p-4"
        >
          <div class="flex flex-wrap items-start justify-between gap-2">
            <div>
              <h2 class="font-semibold">{reminder.title}</h2>
              <p class="text-sm opacity-70">
                {LocalTime.format(reminder.due_at)} Türkiye · {reminder.recurrence}
              </p>
              <p :if={reminder.body} class="mt-2 text-sm">{reminder.body}</p>
            </div>
            <div class="flex gap-2">
              <button
                id={"edit-reminder-#{reminder.id}"}
                class="btn btn-sm"
                phx-click="edit"
                phx-value-id={reminder.id}
              >
                Düzenle
              </button>
              <button
                id={"done-#{reminder.id}"}
                class="btn btn-sm"
                phx-click="done"
                phx-value-id={reminder.id}
              >
                Tamam
              </button>
              <button
                class="btn btn-sm btn-ghost text-error"
                phx-click="delete"
                phx-value-id={reminder.id}
              >
                Sil
              </button>
            </div>
          </div>
        </article>
      </div>
      <h2 class="mb-2 mt-8 font-semibold">Tamamlanan</h2>
      <div id="done-reminders" phx-update="stream" class="grid gap-2">
        <div id="done-reminders-empty" class="hidden only:block text-sm opacity-60">
          Henüz tamamlanan yok.
        </div>
        <article
          :for={{dom_id, reminder} <- @streams.done_reminders}
          id={dom_id}
          class="rounded-xl border border-base-300 p-3 opacity-70"
        >
          <p>{reminder.title}</p>
        </article>
      </div>
    </.toolkit>
    """
  end
end
