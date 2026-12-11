defmodule EAnyPanelWeb.HubLive do
  use EAnyPanelWeb, :live_view
  alias EAnyPanel.{Hub, HubEntry}
  alias EAnyPanel.Hub.NotingenBridge
  alias EAnyPanel.Integrations.OneNote

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if user.role == "admin" do
      month = EAnyPanel.LocalTime.current_month()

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
         due_reminders: EAnyPanel.Reminders.due(user.id),
         price_drops: EAnyPanel.Prices.drops(user.id),
         view_entry: nil,
         customers: NotingenBridge.customers(),
         onenote_ready: OneNote.configured?(),
         bridge_customer: nil,
         bridge_preview: nil,
         bridge_rows: [],
         bridge_conflicts: [],
         durum_text: ""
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

  def handle_event("onenote_preview", %{"customer" => customer}, socket) do
    case NotingenBridge.fetch_customer_html(customer) do
      {:ok, html} ->
        rows = NotingenBridge.parse_onenote_html(html, customer)

        {:noreply,
         assign(socket,
           bridge_customer: customer,
           bridge_preview: OneNote.html_preview(html, 800),
           bridge_rows: rows,
           bridge_conflicts: []
         )}

      {:error, :not_configured} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "OneNote Graph token yok. MICROSOFT_GRAPH_ACCESS_TOKEN tanımlayın veya DURUM.md yapıştırın."
         )}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "OneNote okunamadı: #{inspect(reason)}")}
    end
  end

  def handle_event(
        "durum_validate",
        %{"durum" => %{"customer" => customer, "body" => body}},
        socket
      ) do
    {:noreply, assign(socket, bridge_customer: customer, durum_text: body)}
  end

  def handle_event("durum_parse", %{"durum" => %{"customer" => customer, "body" => body}}, socket) do
    rows = NotingenBridge.parse_durum_markdown(body || "", customer)

    {:noreply,
     assign(socket,
       bridge_customer: customer,
       durum_text: body,
       bridge_preview: "DURUM.md satır sayısı: #{length(rows)}",
       bridge_rows: rows,
       bridge_conflicts: []
     )}
  end

  def handle_event("bridge_import", _, socket) do
    result = NotingenBridge.reconcile(socket.assigns.current_user.id, socket.assigns.bridge_rows)

    message =
      "İçe alınan: #{length(result.created)}; aynı: #{length(result.skipped_same)}; çakışma: #{length(result.conflicts)}"

    {:noreply,
     socket
     |> assign(bridge_conflicts: result.conflicts, bridge_rows: [])
     |> put_flash(:info, message)
     |> reload()}
  end

  def handle_event("bridge_close", _, socket) do
    {:noreply,
     assign(socket,
       bridge_customer: nil,
       bridge_preview: nil,
       bridge_rows: [],
       bridge_conflicts: [],
       durum_text: ""
     )}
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
      <div class="min-h-screen md:flex md:items-start">
        <EAnyPanelWeb.MobileShell.desktop_nav current="alan" />
        <div
          id="notingen"
          class="mx-auto min-w-0 max-w-7xl flex-1 px-4 py-6 sm:px-8 pb-[calc(5.5rem+env(safe-area-inset-bottom))] md:pb-8"
        >
          <header class="flex flex-wrap items-center justify-between gap-3 mb-6 sm:mb-8">
            <div class="min-w-0">
              <p class="text-sm text-primary font-semibold">Kişisel çalışma alanı</p>
              <h1 class="text-3xl font-bold tracking-tight">NOTINGEN</h1>
              <p id="notingen-motto" class="mt-1 text-sm sm:text-base font-medium italic opacity-80">
                Nothing matters?
                <span class="not-italic font-semibold text-primary">NOTINGEN matters.</span>
              </p>
              <p class="mt-2 text-sm sm:text-base opacity-70">
                Notların, günlük çalışmaların ve bağlantıların.
              </p>
            </div>
            <a href="/admin" class="btn btn-outline btn-sm sm:btn-md">Yönetim paneli</a>
          </header>
          <.link navigate={~p"/admin/notingen"} id="back-to-notes" class="btn btn-ghost btn-sm mb-3">
            Notlara dön
          </.link>
          <EAnyPanelWeb.MobileShell.bottom_tabs current="alan" />
          <section
            :if={@price_drops != []}
            id="hub-price-drops"
            class="mb-6 rounded-xl border border-success/40 bg-base-100 p-4"
          >
            <div class="flex flex-wrap items-center justify-between gap-2">
              <h2 class="font-semibold">Fiyatı düşen ürünler</h2>
              <.link navigate={~p"/admin/prices"} class="link text-sm">Fiyat takibi</.link>
            </div>
            <ul class="mt-2 grid gap-1">
              <li :for={product <- @price_drops}>
                {product.title}
                <span class="text-sm opacity-70">
                  · {product.last_price && Decimal.to_string(product.last_price)} {product.currency}
                </span>
              </li>
            </ul>
          </section>
          <section
            :if={@due_reminders != []}
            id="hub-due-reminders"
            class="mb-6 rounded-xl border border-warning/40 bg-base-100 p-4"
          >
            <div class="flex flex-wrap items-center justify-between gap-2">
              <h2 class="font-semibold">Vadesi gelen anımsatıcılar</h2>
              <.link navigate={~p"/admin/reminders"} class="link text-sm">Tümünü aç</.link>
            </div>
            <ul class="mt-2 grid gap-1">
              <li :for={reminder <- @due_reminders}>
                {reminder.title}
                <span class="text-sm opacity-70">
                  · {EAnyPanel.LocalTime.format(reminder.due_at)}
                </span>
              </li>
            </ul>
          </section>
          <nav
            id="notingen-tabs"
            class="flex flex-wrap gap-2 mb-6"
            aria-label="NOTINGEN bölümleri"
          >
            <button
              :for={
                {kind, label} <- [
                  {"note", "Notlar"},
                  {"activity", "Günlük"},
                  {"link", "Bağlantılar"}
                ]
              }
              id={"tab-#{kind}"}
              phx-click="tab"
              phx-value-kind={kind}
              class={[
                "btn flex-1 sm:flex-none",
                if(@kind == kind, do: "btn-primary", else: "btn-ghost")
              ]}
            >
              {label}
            </button>
          </nav>
          <section class="grid gap-3 grid-cols-2 sm:grid-cols-4 mb-4" aria-label="Kaynaklar">
            <a
              href="https://onenote.cloud.microsoft/notebooks"
              target="_blank"
              rel="noopener noreferrer"
              class="hub-source"
            >
              OneNote <span class="hub-source-meta">Defterler</span>
            </a>
            <a
              href="https://onedrive.live.com/"
              target="_blank"
              rel="noopener noreferrer"
              class="hub-source"
            >
              OneDrive <span class="hub-source-meta">Belgeler</span>
            </a>
            <a
              href="https://drive.google.com/"
              target="_blank"
              rel="noopener noreferrer"
              class="hub-source"
            >
              Google Drive <span class="hub-source-meta">Dosyalar</span>
            </a>
            <a
              id="bitwarden-link"
              href="https://vault.e-any.online"
              target="_blank"
              rel="noopener noreferrer"
              class="hub-source"
            >
              Bitwarden <span class="hub-source-meta">Self-host · vault.e-any.online</span>
            </a>
          </section>
          <p class="text-sm opacity-70 mb-3">
            Şifre kasası Vaultwarden (`vault.e-any.online`). Panele şifre alınmaz; sunucuda Bitwarden MCP yok.
          </p>
          <details id="bitwarden-help" class="mb-6 rounded-xl border border-base-300 p-4 text-sm">
            <summary class="cursor-pointer font-medium">Bitwarden istemci bağlantısı</summary>
            <ul class="mt-3 list-disc pl-5 space-y-1 opacity-80">
              <li>
                Sunucu URL’si: <code class="text-xs">https://vault.e-any.online</code>
              </li>
              <li>Mobil/laptop Bitwarden uygulamasında self-hosted / kendi sunucum seç.</li>
              <li>İlk hesap: web kasada Create account; sonra kayıtları kapatacağız.</li>
              <li>Şifreyi NOTINGEN’e yapıştırma. Laptop AI MCP yalnızca lokal kalır.</li>
              <li>
                Uygulama indir:
                <a
                  class="link"
                  href="https://bitwarden.com/download/"
                  target="_blank"
                  rel="noopener noreferrer"
                >
                  bitwarden.com/download
                </a>
              </li>
            </ul>
          </details>
          <section
            id="notingen-customers"
            class="grid gap-3 sm:grid-cols-3 mb-6"
            aria-label="Müşteri OneNote köprüsü"
          >
            <article
              :for={customer <- @customers}
              id={"customer-#{customer.name}"}
              class="rounded-xl bg-base-100 border border-base-300 p-5"
            >
              <h2 class="font-semibold">{customer.name}</h2>
              <p class="text-sm opacity-70 mt-1">
                Günlük asıl: OneNote · özet: {customer.markdown_hint}
              </p>
              <div class="flex flex-wrap gap-2 mt-4">
                <a
                  href={customer.onenote_web_url}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="btn btn-sm btn-outline"
                >
                  OneNote aç
                </a>
                <button
                  :if={@onenote_ready}
                  id={"onenote-preview-#{customer.name}"}
                  phx-click="onenote_preview"
                  phx-value-customer={customer.name}
                  class="btn btn-sm btn-primary"
                >
                  OneNote oku
                </button>
              </div>
            </article>
          </section>
          <details id="durum-import" class="mb-6 rounded-xl border border-base-300 p-4">
            <summary class="cursor-pointer font-medium">NOTINGEN-DURUM.md yapıştır / içe al</summary>
            <.form
              for={
                to_form(
                  %{"customer" => @bridge_customer || "Gratis", "body" => @durum_text},
                  as: :durum
                )
              }
              id="durum-form"
              phx-change="durum_validate"
              phx-submit="durum_parse"
              class="mt-4 grid gap-3"
            >
              <.input
                name="durum[customer]"
                type="select"
                label="Müşteri"
                value={@bridge_customer || "Gratis"}
                options={Enum.map(@customers, &{&1.name, &1.name})}
              />
              <.input
                name="durum[body]"
                type="textarea"
                label="DURUM.md içeriği"
                value={@durum_text}
                rows="8"
                placeholder="Aktivite tablosunu yapıştırın"
              />
              <button id="durum-parse" type="submit" class="btn btn-outline w-fit">
                Satırları çöz
              </button>
            </.form>
          </details>
          <section
            :if={@bridge_preview}
            id="bridge-preview"
            class="mb-6 rounded-xl border border-base-300 p-5"
          >
            <div class="flex flex-wrap justify-between gap-3 mb-3">
              <h2 class="font-semibold">{@bridge_customer} · köprü önizleme</h2>
              <button phx-click="bridge_close" class="btn btn-ghost btn-sm">Kapat</button>
            </div>
            <p class="text-sm whitespace-pre-wrap break-words opacity-80">{@bridge_preview}</p>
            <p class="text-sm mt-3">{length(@bridge_rows)} aday aktivite</p>
            <button
              :if={@bridge_rows != []}
              id="bridge-import"
              phx-click="bridge_import"
              class="btn btn-primary btn-sm mt-3"
            >
              Yeni kayıtları hub’a al
            </button>
            <p class="text-sm opacity-70 mt-2">
              Çakışan kayıt kimlikleri sessizce ezilmez; aşağıda listelenir.
            </p>
          </section>
          <section :if={@bridge_conflicts != []} id="bridge-conflicts" class="mb-6">
            <h2 class="font-semibold mb-2">Çakışmalar</h2>
            <article
              :for={conflict <- @bridge_conflicts}
              class="rounded-xl border border-warning p-4 mb-2"
            >
              <p class="font-medium">{conflict.existing.external_id || conflict.existing.title}</p>
              <p class="text-sm mt-1">Hub: {conflict.existing.title}</p>
              <p class="text-sm">Gelen: {conflict.incoming["title"]}</p>
            </article>
          </section>
          <div class="flex flex-wrap items-end gap-3 mb-6">
            <.form
              for={to_form(%{"q" => @query, "month" => @month})}
              id="hub-filter"
              phx-change="filter"
              class="flex flex-col sm:flex-row flex-wrap gap-3 flex-1 w-full"
            >
              <.input
                name="q"
                value={@query}
                label="Ara"
                placeholder="Başlık, içerik, müşteri…"
                phx-debounce="300"
              />
              <.input name="month" value={@month} type="month" label="Rapor ayı" />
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
              <p class="text-sm mt-2 opacity-70">
                {total.count} kayıt · {total.open} açık / bekleyen
              </p>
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
                <div
                  :if={@preview not in [nil, ""]}
                  id="hub-markdown-preview"
                  class="prose mt-3 max-w-none overflow-x-auto rounded-xl border border-base-300 p-3"
                >
                  {raw(EAnyPanel.Documents.render_body("markdown", @preview))}
                </div>
                <button id="save-entry" type="submit" class="btn btn-primary mt-4 w-full sm:w-auto">
                  Kaydet
                </button>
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
                <h2 class="text-2xl font-bold break-words">{@view_entry.title}</h2>
                <button phx-click="close" class="btn btn-outline shrink-0">Kapat</button>
              </div>
              <div id="hub-note-body" class="prose max-w-none overflow-x-auto leading-relaxed">
                {raw(EAnyPanel.Documents.render_body("markdown", @view_entry.body || ""))}
              </div>
            </section>
          </div>
          <div id="hub-mobile-actions" class="sm:hidden">
            <button id="mobile-new-entry" type="button" phx-click="new" class="btn btn-primary">
              Yeni
            </button>
            <button
              id="mobile-export-entries"
              type="button"
              phx-click="export"
              class="btn btn-outline"
            >
              İndir
            </button>
          </div>
          <aside id="pwa-install" class="mt-8 text-sm opacity-90">
            <button
              id="pwa-install-button"
              type="button"
              class="btn btn-outline w-full sm:w-auto"
              hidden
            >
              NOTINGEN’i yükle
            </button>
            <details class="mt-2">
              <summary class="cursor-pointer">Telefona uygulama olarak ekle</summary>
              <p class="mt-2">
                Android: Chrome menüsünden “Uygulamayı yükle” veya “Ana ekrana ekle”.
              </p>
              <p class="mt-2">
                iPhone: Safari’de Paylaş → Ana Ekrana Ekle.
              </p>
              <p class="mt-2 opacity-70">
                Okuma/yazma için internet gerekir; şifreler Bitwarden’da kalır.
              </p>
            </details>
          </aside>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
