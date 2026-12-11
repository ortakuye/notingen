defmodule EAnyPanelWeb.HomeLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Hub, PersonalPassword, PersonalPasswords}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if user.role == "admin" do
      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "NOTINGEN",
         query: "",
         note_form: note_form(),
         password_form: password_form(),
         editing_note: nil,
         view_note: nil,
         revealed: MapSet.new(),
         due_reminders: EAnyPanel.Reminders.due(user.id),
         price_drops: EAnyPanel.Prices.drops(user.id)
       )
       |> load_notes()
       |> load_passwords()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
       |> redirect(to: "/admin")}
    end
  end

  def handle_event("search", %{"q" => query}, socket) do
    {:noreply, socket |> assign(:query, query) |> load_notes()}
  end

  def handle_event("save_note", %{"note" => attrs}, socket) do
    body = attrs["body"] |> to_string() |> String.trim()
    title = note_title(attrs["title"], body)

    result =
      if body == "" do
        {:error, :empty}
      else
        Hub.save(socket.assigns.current_user.id, socket.assigns.editing_note, %{
          "kind" => "note",
          "title" => title,
          "body" => body,
          "status" => "open"
        })
      end

    case result do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(note_form: note_form(), editing_note: nil, view_note: nil)
         |> put_flash(:info, "Not kaydedildi.")
         |> load_notes()}

      {:error, :empty} ->
        {:noreply, put_flash(socket, :error, "Not boş olamaz.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Not kaydedilemedi.")}
    end
  end

  def handle_event("edit_note", %{"id" => id}, socket) do
    note = Hub.get!(socket.assigns.current_user.id, id)

    {:noreply,
     assign(socket,
       editing_note: note.id,
       view_note: nil,
       note_form: to_form(%{"title" => note.title, "body" => note.body || ""}, as: :note)
     )}
  end

  def handle_event("view_note", %{"id" => id}, socket) do
    {:noreply, assign(socket, view_note: Hub.get!(socket.assigns.current_user.id, id))}
  end

  def handle_event("close_note", _, socket) do
    {:noreply, assign(socket, view_note: nil, editing_note: nil, note_form: note_form())}
  end

  def handle_event("delete_note", %{"id" => id}, socket) do
    Hub.delete(socket.assigns.current_user.id, id)

    {:noreply,
     socket
     |> assign(view_note: nil)
     |> put_flash(:info, "Not silindi.")
     |> load_notes()}
  end

  def handle_event("save_password", %{"password" => attrs}, socket) do
    case PersonalPasswords.create(socket.assigns.current_user.id, attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(password_form: password_form())
         |> put_flash(:info, "Şifre kaydedildi.")
         |> load_passwords()}

      {:error, changeset} ->
        {:noreply, assign(socket, password_form: to_form(changeset, as: :password))}
    end
  end

  def handle_event("reveal_password", %{"id" => id}, socket) do
    case PersonalPasswords.get(socket.assigns.current_user.id, id) do
      nil ->
        {:noreply, socket}

      record ->
        revealed = socket.assigns.revealed

        revealed =
          if MapSet.member?(revealed, record.id) do
            MapSet.delete(revealed, record.id)
          else
            MapSet.put(revealed, record.id)
          end

        {:noreply, assign(socket, revealed: revealed)}
    end
  end

  def handle_event("delete_password", %{"id" => id}, socket) do
    PersonalPasswords.delete(socket.assigns.current_user.id, id)

    {:noreply,
     socket
     |> put_flash(:info, "Şifre silindi.")
     |> load_passwords()}
  end

  defp load_notes(socket) do
    assign(
      socket,
      :notes,
      Hub.list(socket.assigns.current_user.id, "note", socket.assigns.query, "")
    )
  end

  defp load_passwords(socket) do
    assign(socket, :passwords, PersonalPasswords.list(socket.assigns.current_user.id))
  end

  defp note_form do
    to_form(%{"title" => "", "body" => ""}, as: :note)
  end

  defp password_form do
    to_form(PersonalPassword.changeset(%PersonalPassword{}, %{}), as: :password)
  end

  defp note_title(title, body) do
    title = title |> to_string() |> String.trim()

    if title == "" do
      body
      |> String.split("\n", parts: 2)
      |> hd()
      |> String.trim()
      |> String.slice(0, 80)
      |> case do
        "" -> "Not"
        value -> value
      end
    else
      title
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} hub={true}>
      <div class="min-h-screen md:flex md:items-start">
        <EAnyPanelWeb.PersonalNav.desktop_nav current="notingen" />
        <div id="notingen-home" class="mx-auto min-w-0 max-w-5xl flex-1 px-4 py-6 pb-24">
          <EAnyPanelWeb.PersonalNav.personal_nav current="notingen" />
          <header class="mb-5">
            <h1 class="text-3xl font-bold">NOTINGEN</h1>
            <p class="mt-1 text-sm opacity-70">
              Not yazın veya şifre ekleyin. Menü diğer işlere gider.
            </p>
          </header>

          <section
            :if={@due_reminders != []}
            id="hub-due-reminders"
            class="mb-4 rounded-xl border border-warning/40 bg-base-100 p-4"
          >
            <div class="flex items-center justify-between gap-2">
              <h2 class="font-semibold">Vadesi gelenler</h2>
              <.link navigate={~p"/admin/reminders"} class="link text-sm">Anımsatıcılar</.link>
            </div>
            <ul class="mt-2 grid gap-1 text-sm">
              <li :for={reminder <- @due_reminders}>{reminder.title}</li>
            </ul>
          </section>

          <section
            :if={@price_drops != []}
            id="hub-price-drops"
            class="mb-4 rounded-xl border border-success/40 bg-base-100 p-4"
          >
            <div class="flex items-center justify-between gap-2">
              <h2 class="font-semibold">Fiyatı düşenler</h2>
              <.link navigate={~p"/admin/prices"} class="link text-sm">Fiyat takibi</.link>
            </div>
            <ul class="mt-2 grid gap-1 text-sm">
              <li :for={product <- @price_drops}>{product.title}</li>
            </ul>
          </section>

          <div class="grid gap-4 lg:grid-cols-2">
            <section id="quick-note" class="rounded-xl border border-base-300 bg-base-100 p-4">
              <h2 class="text-lg font-semibold">Not</h2>
              <.form
                for={@note_form}
                id="quick-note-form"
                phx-submit="save_note"
                class="mt-3 grid gap-3"
              >
                <.input field={@note_form[:title]} label="Başlık" placeholder="İsteğe bağlı" />
                <.input
                  field={@note_form[:body]}
                  type="textarea"
                  label="Not"
                  rows="6"
                  placeholder="Yazmaya başlayın"
                  required
                />
                <div class="flex flex-wrap gap-2">
                  <button id="save-quick-note" type="submit" class="btn btn-primary">
                    {if @editing_note, do: "Notu güncelle", else: "Notu kaydet"}
                  </button>
                  <button
                    :if={@editing_note}
                    id="cancel-note-edit"
                    type="button"
                    class="btn btn-ghost"
                    phx-click="close_note"
                  >
                    Vazgeç
                  </button>
                </div>
              </.form>
            </section>

            <section id="quick-password" class="rounded-xl border border-base-300 bg-base-100 p-4">
              <h2 class="text-lg font-semibold">Şifre</h2>
              <.form
                for={@password_form}
                id="quick-password-form"
                phx-submit="save_password"
                class="mt-3 grid gap-3"
              >
                <.input
                  field={@password_form[:title]}
                  label="Ad"
                  placeholder="Örn. E-posta"
                  required
                />
                <.input field={@password_form[:username]} label="Kullanıcı adı" />
                <.input field={@password_form[:password]} type="password" label="Şifre" required />
                <.input field={@password_form[:url]} type="url" label="Site" placeholder="https://" />
                <button id="save-quick-password" type="submit" class="btn btn-primary w-fit">
                  Şifreyi kaydet
                </button>
              </.form>
            </section>
          </div>

          <section class="mt-6">
            <div class="mb-3 flex flex-wrap items-end justify-between gap-3">
              <h2 class="text-lg font-semibold">Notlarım</h2>
              <.form for={to_form(%{"q" => @query})} id="note-search" phx-change="search">
                <.input name="q" value={@query} label="Notlarda ara" phx-debounce="250" />
              </.form>
            </div>
            <div id="simple-notes" class="grid gap-3">
              <p :if={@notes == []} id="simple-notes-empty" class="text-sm opacity-60">
                Henüz not yok.
              </p>
              <article
                :for={note <- @notes}
                id={"simple-note-#{note.id}"}
                class="rounded-xl border border-base-300 bg-base-100 p-4"
              >
                <button
                  id={"view-note-#{note.id}"}
                  type="button"
                  class="text-left font-semibold"
                  phx-click="view_note"
                  phx-value-id={note.id}
                >
                  {note.title}
                </button>
                <p class="mt-2 line-clamp-3 whitespace-pre-wrap text-sm opacity-80">{note.body}</p>
                <div class="mt-3 flex gap-2">
                  <button
                    id={"edit-note-#{note.id}"}
                    type="button"
                    class="btn btn-sm btn-outline"
                    phx-click="edit_note"
                    phx-value-id={note.id}
                  >
                    Düzenle
                  </button>
                  <button
                    id={"delete-note-#{note.id}"}
                    type="button"
                    class="btn btn-sm btn-ghost text-error"
                    phx-click="delete_note"
                    phx-value-id={note.id}
                    data-confirm="Bu not silinsin mi?"
                  >
                    Sil
                  </button>
                </div>
              </article>
            </div>
          </section>

          <section class="mt-6">
            <h2 class="mb-3 text-lg font-semibold">Şifrelerim</h2>
            <div id="simple-passwords" class="grid gap-3">
              <p :if={@passwords == []} id="simple-passwords-empty" class="text-sm opacity-60">
                Henüz şifre yok.
              </p>
              <article
                :for={item <- @passwords}
                id={"simple-password-#{item.id}"}
                class="rounded-xl border border-base-300 bg-base-100 p-4"
              >
                <p class="font-semibold">{item.title}</p>
                <p :if={item.username not in [nil, ""]} class="mt-1 text-sm opacity-80">
                  {item.username}
                </p>
                <p class="mt-1 font-mono text-sm">
                  {if MapSet.member?(@revealed, item.id), do: item.password, else: "••••••••"}
                </p>
                <a
                  :if={item.url}
                  href={item.url}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="link mt-1 block break-all text-sm"
                >
                  {item.url}
                </a>
                <div class="mt-3 flex gap-2">
                  <button
                    id={"reveal-password-#{item.id}"}
                    type="button"
                    class="btn btn-sm btn-outline"
                    phx-click="reveal_password"
                    phx-value-id={item.id}
                  >
                    {if MapSet.member?(@revealed, item.id), do: "Gizle", else: "Göster"}
                  </button>
                  <button
                    id={"delete-password-#{item.id}"}
                    type="button"
                    class="btn btn-sm btn-ghost text-error"
                    phx-click="delete_password"
                    phx-value-id={item.id}
                    data-confirm="Bu şifre silinsin mi?"
                  >
                    Sil
                  </button>
                </div>
              </article>
            </div>
          </section>

          <div
            :if={@view_note}
            id="simple-note-view"
            class="hub-dialog"
            role="dialog"
            aria-modal="true"
            aria-label="Notu oku"
          >
            <section class="hub-dialog-box">
              <div class="mb-4 flex justify-between gap-3">
                <h2 class="text-xl font-bold break-words">{@view_note.title}</h2>
                <button
                  id="close-simple-note"
                  type="button"
                  class="btn btn-outline"
                  phx-click="close_note"
                >
                  Kapat
                </button>
              </div>
              <div id="hub-note-body" class="prose max-w-none overflow-x-auto">
                {raw(EAnyPanel.Documents.render_body("markdown", @view_note.body || ""))}
              </div>
            </section>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
