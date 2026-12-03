defmodule EAnyPanelWeb.HubLive do
  use EAnyPanelWeb, :live_view
  alias EAnyPanel.{Hub, HubEntry}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if user.role == "admin" do
      month = Date.utc_today() |> Date.to_iso8601() |> String.slice(0, 7)

      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         kind: "note",
         query: "",
         month: month,
         editing: nil,
         form: nil,
         preview: "",
         totals: [],
         count: 0,
         view_entry: nil
       )
       |> allow_upload(:markdown,
         accept: ~w(.md .markdown .txt),
         max_entries: 1,
         auto_upload: true,
         max_file_size: 200_000
       )
       |> reload()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
       |> redirect(to: "/admin")}
    end
  end

  def handle_event("tab", %{"kind" => kind}, socket) when kind in ~w(note activity link) do
    {:noreply, socket |> assign(kind: kind, editing: nil, form: nil, view_entry: nil) |> reload()}
  end

  def handle_event("filter", %{"q" => q, "month" => month}, socket) do
    {:noreply, socket |> assign(query: q, month: month) |> reload()}
  end

  def handle_event("new", _, socket) do
    entry = %HubEntry{kind: socket.assigns.kind, work_date: Date.utc_today()}

    {:noreply,
     assign(socket, editing: nil, form: to_form(HubEntry.changeset(entry, %{})), preview: "")}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    entry = Hub.get!(socket.assigns.current_user.id, id)

    {:noreply,
     assign(socket,
       editing: entry.id,
       form: to_form(HubEntry.changeset(entry, %{})),
       preview: entry.body || ""
     )}
  end

  def handle_event("view", %{"id" => id}, socket) do
    {:noreply, assign(socket, view_entry: Hub.get!(socket.assigns.current_user.id, id))}
  end

  def handle_event("close", _, socket), do: {:noreply, assign(socket, form: nil, view_entry: nil)}

  def handle_event("validate", %{"hub_entry" => attrs}, socket) do
    entry =
      if socket.assigns.editing,
        do: Hub.get!(socket.assigns.current_user.id, socket.assigns.editing),
        else: %HubEntry{}

    form = entry |> HubEntry.changeset(attrs) |> Map.put(:action, :validate) |> to_form()
    {:noreply, assign(socket, form: form, preview: attrs["body"] || "")}
  end

  def handle_event("save", %{"hub_entry" => attrs}, socket) do
    case Hub.save(socket.assigns.current_user.id, socket.assigns.editing, attrs) do
      {:ok, _} ->
        {:noreply,
         socket |> assign(form: nil, editing: nil) |> put_flash(:info, "Kaydedildi.") |> reload()}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def handle_event("delete", %{"id" => id}, socket) do
    Hub.delete(socket.assigns.current_user.id, id)
    {:noreply, socket |> assign(view_entry: nil) |> reload()}
  end

  def handle_event("import", _, socket) do
    imported =
      consume_uploaded_entries(socket, :markdown, fn %{path: path}, upload ->
        body = File.read!(path)

        if String.valid?(body) do
          Hub.save(socket.assigns.current_user.id, nil, %{
            "kind" => "note",
            "title" => Path.rootname(upload.client_name),
            "body" => body
          })
          |> case do
            {:ok, _} -> {:ok, :ok}
            {:error, _} -> {:ok, :invalid}
          end
        else
          {:ok, :invalid}
        end
      end)

    message =
      if imported == [:ok],
        do: "Markdown notu içe alındı.",
        else: "Dosya alınamadı. UTF-8 Markdown seçin."

    {:noreply, socket |> put_flash(:info, message) |> reload()}
  end

  def handle_event("upload_validate", _, socket), do: {:noreply, socket}

  def handle_event("export", _, socket) do
    entries =
      Hub.list(
        socket.assigns.current_user.id,
        socket.assigns.kind,
        socket.assigns.query,
        socket.assigns.month
      )

    body =
      Enum.map_join(entries, "\n\n---\n\n", fn e ->
        "# #{e.title}\n\nKategori: #{e.category || "Genel"}\nTarih: #{e.work_date || ""}\nSüre: #{e.minutes} dakika\nDurum: #{status(e.status)}\n#{e.url || ""}\n\n#{e.body || ""}"
      end)

    {:noreply,
     push_event(socket, "hub-download", %{name: "NOTINGEN-#{socket.assigns.kind}.md", body: body})}
  end

  defp reload(socket) do
    rows =
      Hub.list(
        socket.assigns.current_user.id,
        socket.assigns.kind,
        socket.assigns.query,
        socket.assigns.month
      )

    socket
    |> stream(:entries, rows, reset: true)
    |> assign(count: length(rows), totals: Hub.totals(rows))
  end

  defp status("open"), do: "Açık"
  defp status("waiting"), do: "Bekliyor"
  defp status("done"), do: "Tamamlandı"
  defp hours(minutes), do: :erlang.float_to_binary(minutes / 60, decimals: 1)

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} hub={true}>
      <div id="notingen" class="mx-auto max-w-7xl px-4 py-6 sm:px-8">
        <header class="flex flex-wrap items-center justify-between gap-4 mb-8">
          <div>
            <p class="text-sm text-primary font-semibold">Kişisel çalışma alanı</p>
            <h1 class="text-3xl font-bold">NOTINGEN</h1>
            <p class="mt-2 opacity-70">Notların, günlük çalışmaların ve bağlantıların.</p>
          </div>
          <a href="/admin" class="btn btn-outline">Yönetim paneli</a>
        </header>
        <nav class="flex flex-wrap gap-2 mb-6" aria-label="NOTINGEN bölümleri">
          <button
            :for={
              {kind, label} <- [
                {"note", "Notlar"},
                {"activity", "Günlük ve rapor"},
                {"link", "Bağlantılar"}
              ]
            }
            id={"tab-#{kind}"}
            phx-click="tab"
            phx-value-kind={kind}
            class={["btn", if(@kind == kind, do: "btn-primary", else: "btn-ghost")]}
          >
            {label}
          </button>
        </nav>
        <section class="grid gap-3 sm:grid-cols-4 mb-6" aria-label="Kaynaklar">
          <a
            href="https://onenote.cloud.microsoft/notebooks"
            target="_blank"
            rel="noopener noreferrer"
            class="hub-source"
          >
            OneNote · Defterler
          </a>
          <a
            href="https://onedrive.live.com/"
            target="_blank"
            rel="noopener noreferrer"
            class="hub-source"
          >
            OneDrive · Belgeler
          </a>
          <a
            href="https://drive.google.com/"
            target="_blank"
            rel="noopener noreferrer"
            class="hub-source"
          >
            Google Drive
          </a>
          <a
            href="https://vault.bitwarden.com/"
            target="_blank"
            rel="noopener noreferrer"
            class="hub-source"
          >
            Bitwarden · Şifreler
          </a>
        </section>
        <p class="text-sm opacity-70 mb-6">
          Bu kaynaklar bağlantıyla açılır; otomatik eşitleme henüz bağlı değil. Şifreleri Bitwarden’da saklayın.
        </p>
        <div class="flex flex-wrap items-end gap-3 mb-6">
          <.form
            for={to_form(%{"q" => @query, "month" => @month})}
            id="hub-filter"
            phx-change="filter"
            class="flex flex-wrap gap-3 flex-1"
          >
            <.input
              name="q"
              value={@query}
              label="Başlık, içerik, müşteri veya kategori"
              phx-debounce="300"
            />
            <.input name="month" value={@month} type="month" label="Rapor ayı (günlük)" />
          </.form>
          <button id="new-entry" phx-click="new" class="btn btn-primary">Yeni kayıt</button>
          <button id="export-entries" phx-click="export" class="btn btn-outline">
            Markdown indir
          </button>
        </div>
        <section
          :if={@kind == "activity"}
          id="monthly-summary"
          class="grid sm:grid-cols-2 lg:grid-cols-3 gap-3 mb-6"
        >
          <article :for={total <- @totals} class="rounded-xl bg-base-100 border border-base-300 p-5">
            <h2 class="font-semibold">{total.name}</h2>
            <p class="text-3xl font-bold mt-2">
              {hours(total.minutes)} <span class="text-base font-normal">saat</span>
            </p>
            <p class="text-sm mt-2 opacity-70">{total.count} kayıt · {total.open} açık / bekleyen</p>
          </article>
        </section>
        <details :if={@kind == "note"} class="mb-6 rounded-xl border border-base-300 p-4">
          <summary class="cursor-pointer font-medium">Bilgisayardan Markdown ekle</summary>
          <.form
            for={to_form(%{})}
            id="markdown-import"
            phx-change="upload_validate"
            phx-submit="import"
            class="mt-4 flex flex-wrap gap-3 items-center"
          >
            <.live_file_input upload={@uploads.markdown} class="file-input max-w-full" />
            <button
              class="btn btn-outline"
              type="submit"
              disabled={
                @uploads.markdown.entries == [] or
                  Enum.any?(@uploads.markdown.entries, &(not &1.done?))
              }
            >
              İçe al
            </button>
            <p :for={error <- upload_errors(@uploads.markdown)} class="text-error">
              {inspect(error)}
            </p>
            <p :for={entry <- @uploads.markdown.entries} class="text-sm">
              {entry.client_name} · %{entry.progress}
              <span :for={error <- upload_errors(@uploads.markdown, entry)} class="text-error">
                {inspect(error)}
              </span>
            </p>
          </.form>
        </details>
        <p class="text-sm opacity-70 mb-3">{@count} kayıt</p>
        <div id="hub-entries" phx-update="stream" class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          <div
            id="hub-empty"
            class="hidden only:block col-span-full rounded-xl border border-dashed border-base-300 p-10 text-center"
          >
            Henüz kayıt yok. Yeni kayıt ekleyin veya filtreyi değiştirin.
          </div>
          <article
            :for={{dom_id, entry} <- @streams.entries}
            id={dom_id}
            class="rounded-xl bg-base-100 border border-base-300 p-5 min-w-0"
          >
            <div class="flex flex-wrap gap-2 text-sm mb-3">
              <span class="badge badge-outline">{entry.category || "Genel"}</span><span>{status(entry.status)}</span>
            </div>
            <button
              phx-click="view"
              phx-value-id={entry.id}
              class="text-left text-lg font-semibold break-words"
            >
              {entry.title}
            </button>
            <p :if={entry.kind == "activity"} class="text-sm mt-2 opacity-70">
              {entry.work_date} · {entry.minutes} dk
            </p>
            <p class="mt-3 whitespace-pre-wrap break-words line-clamp-4 opacity-80">{entry.body}</p>
            <a
              :if={entry.url}
              href={entry.url}
              target="_blank"
              rel="noopener noreferrer"
              class="link link-primary block mt-3 break-all"
            >
              Bağlantıyı aç
            </a>
            <div class="flex gap-2 mt-5">
              <button
                id={"edit-#{entry.id}"}
                phx-click="edit"
                phx-value-id={entry.id}
                class="btn btn-sm btn-outline"
              >
                Düzenle
              </button>
              <button
                phx-click="delete"
                phx-value-id={entry.id}
                data-confirm="Bu kayıt silinsin mi?"
                class="btn btn-sm btn-ghost text-error"
              >
                Sil
              </button>
            </div>
          </article>
        </div>
        <div
          :if={@form}
          class="hub-dialog"
          role="dialog"
          aria-modal="true"
          aria-label="Kayıt düzenle"
        >
          <section class="hub-dialog-box">
            <div class="flex justify-between items-center mb-5">
              <h2 class="text-xl font-bold">
                {if @editing, do: "Kaydı düzenle", else: "Yeni kayıt"}
              </h2>
              <button phx-click="close" class="btn btn-ghost" aria-label="Kapat">Kapat</button>
            </div>
            <.form for={@form} id="hub-entry-form" phx-change="validate" phx-submit="save">
              <input type="hidden" name="hub_entry[kind]" value={@form[:kind].value} />
              <.input field={@form[:title]} label="Başlık" required />
              <div class="grid sm:grid-cols-2 gap-3">
                <.input
                  field={@form[:category]}
                  label="Müşteri / kategori"
                  placeholder="Köksan, Gratis, Mata, Kişisel…"
                />
                <.input
                  field={@form[:status]}
                  type="select"
                  label="Durum"
                  options={[{"Açık", "open"}, {"Bekliyor", "waiting"}, {"Tamamlandı", "done"}]}
                />
              </div>
              <div :if={@form[:kind].value == "activity"} class="grid sm:grid-cols-2 gap-3">
                <.input field={@form[:work_date]} type="date" label="Çalışma tarihi" required />
                <.input
                  field={@form[:minutes]}
                  type="number"
                  label="Harcanan süre (dakika)"
                  min="0"
                  max="1440"
                />
              </div>
              <.input
                field={@form[:url]}
                type="url"
                label="Belge / kaynak bağlantısı"
                placeholder="https://…"
              />
              <.input
                field={@form[:body]}
                type="textarea"
                label="Not / yapılan çalışma (Markdown)"
                rows="12"
                phx-debounce="300"
              />
              <button id="save-entry" type="submit" class="btn btn-primary mt-4">Kaydet</button>
            </.form>
          </section>
        </div>
        <div
          :if={@view_entry}
          class="hub-dialog"
          role="dialog"
          aria-modal="true"
          aria-label="Notu oku"
        >
          <section class="hub-dialog-box">
            <div class="flex justify-between gap-3 mb-6">
              <h2 class="text-2xl font-bold">{@view_entry.title}</h2>
              <button phx-click="close" class="btn btn-outline">Kapat</button>
            </div>
            <pre class="whitespace-pre-wrap break-words font-sans leading-relaxed">{@view_entry.body}</pre>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
