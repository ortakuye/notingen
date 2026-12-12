defmodule EAnyPanelWeb.HomeLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Content, Hub, Prices, Sharing, Social, TestWizards}
  alias EAnyPanel.Content.{Migrate, Templates}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if user.role == "admin" do
      if connected?(socket) do
        Content.ensure_builtins!()
        Migrate.run_for_user(user.id)
      end

      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "Notlar",
         query: "",
         note: nil,
         view: "all",
         view_blocks: [],
         templates: Templates.list(user.id),
         editor_status: "",
         import_open?: false,
         share_confirm: nil,
         note_has_password?: false,
         device_count: 0,
         draft_url: "",
         draft_title: "",
         wizard_banner: wizard_banner(user.id)
       )
       |> load_notes()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
       |> redirect(to: "/admin/dashboard")}
    end
  end

  defp wizard_banner(user_id) do
    case TestWizards.current_wizard() do
      nil ->
        nil

      wizard ->
        progress = TestWizards.progress(user_id, wizard)

        if progress.complete? do
          nil
        else
          %{
            version: wizard.version,
            title: wizard.title,
            remaining: progress.remaining,
            total: progress.total,
            href: "/admin/notingen/deneme/#{wizard.version}"
          }
        end
    end
  end

  def handle_params(%{"id" => id}, _uri, socket) do
    note = Hub.get!(socket.assigns.current_user.id, id)
    has_password? = note_has_password?(socket.assigns.current_user.id, note.id)

    {:noreply,
     socket
     |> assign(
       note: note,
       note_has_password?: has_password?,
       page_title: note.title,
       editor_status: "",
       view: "all",
       share_confirm: nil
     )
     |> push_event("note-editor:set", %{markdown: note.body || ""})}
  end

  def handle_params(params, _uri, socket) do
    view = Map.get(params, "view", "all")
    view = if Map.has_key?(Content.views(), view), do: view, else: "all"

    {:noreply,
     socket
     |> assign(
       note: nil,
       view: view,
       page_title: Content.view_label(view),
       draft_url: params["url"] || "",
       draft_title: params["title"] || ""
     )
     |> load_view()}
  end

  def handle_event("search", %{"q" => query}, socket) do
    {:noreply, socket |> assign(:query, query) |> load_notes() |> load_view()}
  end

  def handle_event("set_view", %{"view" => view}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/notingen?view=#{view}")}
  end

  def handle_event("new", _, socket) do
    {:ok, note} =
      Content.create_page(socket.assigns.current_user.id, %{"title" => "Yeni not"})

    {:noreply, push_patch(socket, to: ~p"/admin/notingen/n/#{note.id}")}
  end

  def handle_event("new_from_template", %{"slug" => slug}, socket) do
    {:ok, note} = Content.create_from_template(socket.assigns.current_user.id, slug)
    {:noreply, push_patch(socket, to: ~p"/admin/notingen/n/#{note.id}")}
  end

  def handle_event("toggle_block", %{"id" => id}, socket) do
    {:ok, _} = Content.toggle_block(socket.assigns.current_user.id, id)
    {:noreply, load_view(socket)}
  end

  def handle_event("open", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/notingen/n/#{id}")}
  end

  def handle_event("back", _, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/notingen")}
  end

  def handle_event("autosave_note", %{"body" => body} = params, socket) do
    note = socket.assigns.note

    if note do
      title =
        params
        |> Map.get("title", note.title)
        |> note_title(body)

      case Hub.save(socket.assigns.current_user.id, note.id, %{
             "kind" => "note",
             "title" => title,
             "body" => body || "",
             "status" => note.status || "open",
             "pinned" => note.pinned,
             "tags" => note.tags || ""
           }) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(note: updated, editor_status: "Kaydedildi", page_title: updated.title)
           |> push_event("note-editor:saved", %{})
           |> load_notes()}

        {:error, _} ->
          {:noreply, assign(socket, editor_status: "Kaydedilemedi")}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("update_meta", %{"note" => attrs}, socket) do
    note = socket.assigns.note

    case Hub.save(socket.assigns.current_user.id, note.id, %{
           "kind" => "note",
           "title" => attrs["title"] || note.title,
           "body" => note.body || "",
           "status" => note.status || "open",
           "pinned" => note.pinned,
           "tags" => attrs["tags"] || ""
         }) do
      {:ok, updated} ->
        {:noreply, socket |> assign(note: updated, page_title: updated.title) |> load_notes()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Başlık kaydedilemedi.")}
    end
  end

  def handle_event("toggle_pin", %{"id" => id}, socket) do
    {:ok, _} = Hub.toggle_pin(socket.assigns.current_user.id, id)

    socket =
      if socket.assigns.note && to_string(socket.assigns.note.id) == to_string(id) do
        assign(socket, note: Hub.get!(socket.assigns.current_user.id, id))
      else
        socket
      end

    {:noreply, load_notes(socket)}
  end

  def handle_event("delete_note", %{"id" => id}, socket) do
    Hub.delete(socket.assigns.current_user.id, id)

    {:noreply,
     socket
     |> put_flash(:info, "Not silindi.")
     |> push_navigate(to: ~p"/admin/notingen")}
  end

  def handle_event("toggle_import", _, socket) do
    {:noreply, assign(socket, import_open?: !socket.assigns.import_open?)}
  end

  def handle_event("ask_share", %{"visibility" => visibility}, socket)
      when visibility in ~w(followers public) do
    note = socket.assigns.note

    if socket.assigns[:note_has_password?] ||
         note_has_password?(socket.assigns.current_user.id, note.id) do
      {:noreply, put_flash(socket, :error, "Şifre bloğu içeren notlar paylaşılamaz.")}
    else
      audience =
        case visibility do
          "public" -> "Herkese açık bağlantı (internet)"
          "followers" -> "Yalnızca sizi takip edenler"
        end

      {:noreply,
       assign(socket, share_confirm: %{visibility: visibility, audience: audience, id: note.id})}
    end
  end

  def handle_event("cancel_share", _, socket), do: {:noreply, assign(socket, share_confirm: nil)}

  def handle_event("confirm_share", _, socket) do
    %{visibility: visibility, id: id} = socket.assigns.share_confirm

    case Sharing.share_note!(socket.assigns.current_user, id, visibility, true) do
      {:ok, note} ->
        _ = Social.publish_from_note!(socket.assigns.current_user, note.id)

        {:noreply,
         socket
         |> assign(note: note, share_confirm: nil)
         |> put_flash(:info, "Paylaşım açıldı. İstediğiniz zaman geri alabilirsiniz.")
         |> load_notes()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Paylaşılamadı.")}
    end
  end

  def handle_event("unshare", _, socket) do
    {:ok, note} = Sharing.unshare_note!(socket.assigns.current_user, socket.assigns.note.id)
    Social.revoke_for_note!(socket.assigns.current_user, note.id)

    {:noreply,
     socket
     |> assign(note: note)
     |> put_flash(:info, "Paylaşım kapatıldı.")
     |> load_notes()}
  end

  def handle_event("add_due_todo", %{"text" => text}, socket) do
    due =
      DateTime.utc_now()
      |> DateTime.add(3 * 3600, :second)
      |> DateTime.truncate(:second)

    {:ok, _} = Content.add_todo(socket.assigns.current_user.id, text || "Yapılacak", due)
    {:noreply, socket |> load_view() |> put_flash(:info, "Yapılacak eklendi")}
  end

  def handle_event("add_shopping_item", %{"text" => text, "quantity" => qty}, socket) do
    text = String.trim(to_string(text || ""))

    if text == "" do
      {:noreply, put_flash(socket, :error, "Ürün adı gerekli")}
    else
      {:ok, _} = Content.add_shopping_item(socket.assigns.current_user.id, text, qty || "1")
      {:noreply, socket |> load_view() |> put_flash(:info, "Alışverişe eklendi")}
    end
  end

  def handle_event("add_link", %{"url" => url} = params, socket) do
    url = String.trim(to_string(url || ""))

    if url == "" do
      {:noreply, put_flash(socket, :error, "URL gerekli")}
    else
      {:ok, _} =
        Content.add_link_block(socket.assigns.current_user.id, %{
          "url" => url,
          "title" => params["title"] || url
        })

      {:noreply,
       socket
       |> assign(draft_url: "", draft_title: "")
       |> load_view()
       |> put_flash(:info, "Bağlantı kaydedildi")}
    end
  end

  def handle_event("add_price", %{"url" => url} = params, socket) do
    url = String.trim(to_string(url || ""))
    title = String.trim(to_string(params["title"] || ""))

    if url == "" do
      {:noreply, put_flash(socket, :error, "Ürün URL gerekli")}
    else
      case Prices.create(socket.assigns.current_user.id, %{
             "url" => url,
             "title" => if(title == "", do: url, else: title),
             "target_price" => params["target_price"],
             "currency" => params["currency"] || "TRY"
           }) do
        {:ok, product} ->
          _ = Content.add_price_watch(socket.assigns.current_user.id, product)

          {:noreply,
           socket
           |> assign(draft_url: "", draft_title: "")
           |> load_view()
           |> put_flash(:info, "Fiyat takibi eklendi")}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Fiyat eklenemedi")}
      end
    end
  end

  def handle_event("device_vault_status", _payload, socket), do: {:noreply, socket}

  def handle_event("device_vault_index", %{"count" => count}, socket) do
    {:noreply, assign(socket, device_count: count)}
  end

  def handle_event(
        "import_markdown",
        %{"markdown" => %{"body" => body, "title" => title}},
        socket
      ) do
    body = body |> to_string() |> String.trim()
    title = note_title(title, body)

    if body == "" do
      {:noreply, put_flash(socket, :error, "İçe aktarılacak metin boş.")}
    else
      {:ok, note} =
        Hub.save(socket.assigns.current_user.id, nil, %{
          "kind" => "note",
          "title" => title,
          "body" => body,
          "status" => "open"
        })

      {:noreply,
       socket
       |> assign(import_open?: false)
       |> put_flash(:info, "Not içe aktarıldı.")
       |> push_navigate(to: ~p"/admin/notingen/n/#{note.id}")}
    end
  end

  defp load_notes(socket) do
    assign(
      socket,
      :notes,
      Hub.list(socket.assigns.current_user.id, "note", socket.assigns.query, "")
    )
  end

  defp load_view(socket) do
    view = socket.assigns[:view] || "all"

    blocks =
      if view == "all" do
        []
      else
        Content.list_view(socket.assigns.current_user.id, view)
      end

    assign(socket, view_blocks: blocks, page_title: Content.view_label(view))
  end

  defp note_title(title, body) do
    title = title |> to_string() |> String.trim()

    if title == "" or title == "Yeni not" do
      body
      |> to_string()
      |> String.split("\n", parts: 2)
      |> hd()
      |> String.trim()
      |> String.replace(~r/^#+\s*/, "")
      |> String.slice(0, 80)
      |> case do
        "" -> "Yeni not"
        value -> value
      end
    else
      title
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="notingen"
      title={@page_title}
      show_fab={is_nil(@note)}
      fab_event="new"
      fab_label="Yeni not"
    >
      <:actions>
        <%= if @note do %>
          <button id="back-notes" type="button" class="btn btn-ghost btn-sm" phx-click="back">
            Liste
          </button>
          <button
            id={"pin-note-#{@note.id}"}
            type="button"
            class="btn btn-outline btn-sm"
            phx-click="toggle_pin"
            phx-value-id={@note.id}
          >
            {if @note.pinned, do: "Sabiti kaldır", else: "Sabitle"}
          </button>
          <button
            id={"delete-note-#{@note.id}"}
            type="button"
            class="btn btn-ghost btn-sm text-error"
            phx-click="delete_note"
            phx-value-id={@note.id}
            data-confirm="Bu not silinsin mi?"
          >
            Sil
          </button>
        <% else %>
          <button
            id="toggle-import"
            type="button"
            class="btn btn-ghost btn-sm"
            phx-click="toggle_import"
          >
            İçe aktar
          </button>
        <% end %>
      </:actions>

      <%= if @note do %>
        <section id="note-editor-page" class="grid gap-3">
          <.form
            for={to_form(%{"title" => @note.title, "tags" => @note.tags || ""}, as: :note)}
            id="note-meta-form"
            phx-change="update_meta"
            phx-submit="update_meta"
            class="grid gap-2"
          >
            <.input name="note[title]" value={@note.title} label="Başlık" />
            <.input
              name="note[tags]"
              value={@note.tags || ""}
              label="Etiketler"
              placeholder="iş, kişisel"
            />
          </.form>
          <div class="flex items-center justify-between text-xs opacity-70">
            <span>Otomatik kaydedilir · Markdown olarak saklanır</span>
            <span id="editor-status" data-editor-status>{@editor_status}</span>
          </div>

          <section id="note-share-box" class="rounded-xl border border-base-300 bg-base-100 p-3">
            <div :if={@note_has_password?} id="password-unshareable" class="text-sm opacity-80">
              Bu notta şifre bloğu var — paylaşım kapalı.
            </div>
            <div :if={!@note_has_password?} class="flex flex-wrap items-center justify-between gap-2">
              <p class="text-sm">
                <span class="opacity-70">Paylaşım:</span>
                <span id="note-visibility" class="font-medium">{@note.visibility || "private"}</span>
              </p>
              <div class="flex flex-wrap gap-2">
                <button
                  id="share-followers"
                  type="button"
                  class="btn btn-sm btn-outline min-h-11"
                  phx-click="ask_share"
                  phx-value-visibility="followers"
                >
                  Takipçiler
                </button>
                <button
                  id="share-public"
                  type="button"
                  class="btn btn-sm btn-outline min-h-11"
                  phx-click="ask_share"
                  phx-value-visibility="public"
                >
                  Herkese açık
                </button>
                <button
                  :if={@note.visibility != "private"}
                  id="unshare-note"
                  type="button"
                  class="btn btn-sm btn-ghost min-h-11"
                  phx-click="unshare"
                >
                  Kapat
                </button>
              </div>
            </div>
            <p
              :if={@note.visibility == "public" and @note.public_slug}
              id="note-public-url"
              class="mt-2 break-all text-xs"
            >
              <a class="link" href={~p"/p/#{@note.public_slug}"} target="_blank">
                /p/{@note.public_slug}
              </a>
            </p>
            <div
              :if={@share_confirm}
              id="share-confirm"
              class="mt-3 rounded-lg border border-warning/40 bg-warning/10 p-3"
            >
              <p class="text-sm">
                Bu notu şununla paylaşmak üzeresiniz: <strong>{@share_confirm.audience}</strong>
              </p>
              <div class="mt-2 flex gap-2">
                <button
                  id="confirm-share"
                  type="button"
                  class="btn btn-sm btn-primary min-h-11"
                  phx-click="confirm_share"
                >
                  Onayla ve paylaş
                </button>
                <button
                  id="cancel-share"
                  type="button"
                  class="btn btn-sm btn-ghost min-h-11"
                  phx-click="cancel_share"
                >
                  Vazgeç
                </button>
              </div>
            </div>
          </section>

          <div class="note-editor-wrap relative" id="note-editor-shell">
            <div
              id="note-editor-toolbar"
              data-editor-toolbar
              class="note-editor-toolbar"
              role="toolbar"
              aria-label="Biçim"
            >
              <button type="button" class="toolbar-btn" data-cmd="h1" aria-label="Başlık 1">
                H1
              </button>
              <button type="button" class="toolbar-btn" data-cmd="h2" aria-label="Başlık 2">
                H2
              </button>
              <button type="button" class="toolbar-btn" data-cmd="bold" aria-label="Kalın">B</button>
              <button type="button" class="toolbar-btn" data-cmd="italic" aria-label="İtalik">
                I
              </button>
              <button type="button" class="toolbar-btn" data-cmd="todo" aria-label="Yapılacak">
                Todo
              </button>
              <button type="button" class="toolbar-btn" data-cmd="bullet" aria-label="Liste">
                Liste
              </button>
              <button type="button" class="toolbar-btn" data-cmd="link" aria-label="Bağlantı">
                Link
              </button>
              <button type="button" class="toolbar-btn" data-cmd="slash" aria-label="Komutlar">
                /
              </button>
            </div>
            <div
              id={"note-editor-#{@note.id}"}
              phx-hook="NoteEditor"
              phx-update="ignore"
              data-markdown={@note.body || ""}
              data-title={@note.title}
              class="note-editor-host"
            >
            </div>
            <div id="slash-menu" data-slash-menu hidden class="slash-menu"></div>
          </div>
        </section>
      <% else %>
        <section id="notes-home" class="grid gap-4">
          <div
            :if={@wizard_banner}
            id="wizard-banner"
            class="rounded-2xl border border-primary/40 bg-primary/10 p-4"
          >
            <p class="text-sm font-semibold text-primary">Yenilikleri dene</p>
            <p class="mt-1 text-sm opacity-80">
              {@wizard_banner.title} · {@wizard_banner.remaining} adım kaldı
            </p>
            <.link
              id="wizard-banner-start"
              navigate={@wizard_banner.href}
              class="btn btn-primary mt-3 min-h-11 w-full sm:w-auto"
            >
              Yenilikleri dene ({@wizard_banner.total} adım)
            </.link>
          </div>

          <div
            id="apk-download-card"
            class="rounded-2xl border border-base-300 bg-base-100 p-4"
          >
            <p class="text-sm font-semibold text-primary">Android uygulaması</p>
            <p class="mt-1 text-sm opacity-80">
              Telefona kurmak için APK’yı panel üzerinden indirin (giriş gerekir).
            </p>
            <div class="mt-3 flex flex-wrap gap-2">
              <.link
                id="apk-download-card-btn"
                navigate={~p"/admin/notingen/indir"}
                class="btn btn-outline min-h-11 w-full sm:w-auto"
              >
                Android uygulamasını indir
              </.link>
              <form
                id="home-logout"
                action={~p"/logout"}
                method="post"
                class="w-full sm:w-auto"
              >
                <input type="hidden" name="_method" value="delete" />
                <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
                <button
                  id="home-logout-btn"
                  type="submit"
                  class="btn btn-ghost min-h-11 w-full text-error"
                >
                  Çıkış yap
                </button>
              </form>
            </div>
          </div>

          <div
            id="notes-views"
            class="flex gap-2 overflow-x-auto pb-1"
            role="tablist"
            aria-label="Görünümler"
          >
            <button
              :for={{key, meta} <- Content.views()}
              id={"view-" <> key}
              type="button"
              role="tab"
              aria-selected={@view == key}
              class={[
                "btn btn-sm min-h-11 shrink-0",
                @view == key && "btn-primary",
                @view != key && "btn-ghost"
              ]}
              phx-click="set_view"
              phx-value-view={key}
            >
              {meta.label}
            </button>
          </div>

          <div id="notes-templates" class="flex flex-wrap gap-2">
            <button
              :for={tpl <- @templates}
              id={"tpl-" <> tpl.slug}
              type="button"
              class="btn btn-outline btn-sm min-h-11"
              phx-click="new_from_template"
              phx-value-slug={tpl.slug}
            >
              {tpl.title}
            </button>
          </div>

          <.form for={to_form(%{"q" => @query})} id="note-search" phx-change="search" class="max-w-md">
            <.input name="q" value={@query} label="Notlarda ara" phx-debounce="250" />
          </.form>

          <section :if={@view != "all"} id="view-blocks" class="grid gap-2">
            <form
              :if={@view in ["todos", "due"]}
              id="add-due-todo"
              phx-submit="add_due_todo"
              class="flex gap-2"
            >
              <input
                name="text"
                class="input input-bordered min-h-11 flex-1"
                placeholder="Yeni yapılacak (bugün vadeli)"
                required
              />
              <button type="submit" class="btn btn-primary min-h-11">Ekle</button>
            </form>
            <form
              :if={@view == "shopping"}
              id="add-shopping-item"
              phx-submit="add_shopping_item"
              class="flex flex-wrap gap-2"
            >
              <input
                name="text"
                class="input input-bordered min-h-11 flex-1"
                placeholder="Ürün"
                required
              />
              <input
                name="quantity"
                class="input input-bordered min-h-11 w-24"
                placeholder="Adet"
                value="1"
              />
              <button type="submit" class="btn btn-primary min-h-11">Ekle</button>
            </form>
            <form
              :if={@view == "links"}
              id="add-link"
              phx-submit="add_link"
              class="grid gap-2 sm:grid-cols-[1fr_1fr_auto]"
            >
              <input
                name="url"
                class="input input-bordered min-h-11"
                placeholder="https://"
                value={@draft_url}
                required
              />
              <input
                name="title"
                class="input input-bordered min-h-11"
                placeholder="Başlık"
                value={@draft_title}
              />
              <button type="submit" class="btn btn-primary min-h-11">Kaydet</button>
            </form>
            <form
              :if={@view == "prices"}
              id="add-price"
              phx-submit="add_price"
              class="grid gap-2"
            >
              <input
                name="url"
                class="input input-bordered min-h-11"
                placeholder="Ürün URL"
                value={@draft_url}
                required
              />
              <div class="flex flex-wrap gap-2">
                <input
                  name="title"
                  class="input input-bordered min-h-11 flex-1"
                  placeholder="Başlık"
                  value={@draft_title}
                />
                <input
                  name="target_price"
                  class="input input-bordered min-h-11 w-28"
                  placeholder="Hedef"
                />
                <input name="currency" class="input input-bordered min-h-11 w-20" value="TRY" />
                <button id="watch-product" type="submit" class="btn btn-primary min-h-11">
                  Takip et
                </button>
              </div>
              <p class="text-xs opacity-60">
                Paylaşım / bookmarklet: /admin/prices?url=… (NOTINGEN fiyat görünümüne yönlenir)
              </p>
            </form>
            <p :if={@view_blocks == []} class="py-6 text-center text-sm opacity-60">
              Bu görünümde öğe yok.
            </p>
            <article
              :for={block <- @view_blocks}
              id={"view-block-#{block.id}"}
              class="rounded-xl border border-base-300 bg-base-100 p-3"
            >
              <div class="flex items-start gap-3">
                <button
                  :if={block.type in ["todo", "checklist_item"]}
                  type="button"
                  id={"toggle-block-#{block.id}"}
                  class="btn btn-ghost btn-sm min-h-11 min-w-11"
                  phx-click="toggle_block"
                  phx-value-id={block.id}
                  aria-label="İşaretle"
                >
                  {if block.checked, do: "✓", else: "○"}
                </button>
                <div class="min-w-0 flex-1">
                  <p class="font-medium">
                    {Map.get(block.attrs || %{}, "text") || Map.get(block.attrs || %{}, "title") ||
                      block.type}
                  </p>
                  <p class="text-xs opacity-60">
                    {(block.page && block.page.title) || "Sayfa"}
                    <%= if block.due_at do %>
                      · {Calendar.strftime(block.due_at, "%d.%m %H:%M")}
                    <% end %>
                  </p>
                  <p
                    :if={block.type == "link"}
                    class="truncate text-xs text-primary"
                  >
                    {Map.get(block.attrs || %{}, "url")}
                  </p>
                  <p :if={block.type == "price_watch"} class="text-xs">
                    {Map.get(block.attrs || %{}, "last_price") || "—"}
                    {Map.get(block.attrs || %{}, "currency")}
                  </p>
                </div>
                <button
                  type="button"
                  class="btn btn-ghost btn-sm"
                  phx-click="open"
                  phx-value-id={block.page_id}
                >
                  Aç
                </button>
              </div>
            </article>
          </section>

          <section
            :if={@view == "all"}
            id="device-vault-notes"
            phx-hook="DeviceVault"
            phx-update="ignore"
            data-kind="note"
            class="rounded-xl border border-warning/40 bg-base-100 p-4"
          >
            <div class="flex items-start justify-between gap-2">
              <div>
                <p class="font-semibold">🔒 Sadece bu cihazda</p>
                <p class="mt-1 text-xs opacity-70">
                  Bu notlar tarayıcınızda şifreli saklanır. Sunucu düz metni asla almaz.
                  Tarayıcı verisini silerseniz ve yedeğiniz yoksa kaybolur.
                </p>
              </div>
            </div>
            <div data-vault-locked class="mt-3">
              <form
                data-vault-unlock
                id="device-vault-unlock"
                class="grid gap-2 sm:grid-cols-[1fr_auto]"
              >
                <input
                  class="input input-bordered w-full"
                  type="password"
                  name="passphrase"
                  placeholder="Cihaz parolası"
                  required
                  autocomplete="off"
                />
                <button class="btn btn-outline" type="submit">Cihaz kasasını aç</button>
              </form>
            </div>
            <div data-vault-open hidden class="mt-3 grid gap-3">
              <div class="grid gap-2">
                <input class="input input-bordered w-full" name="local_title" placeholder="Başlık" />
                <textarea
                  class="textarea textarea-bordered w-full"
                  name="local_body"
                  rows="4"
                  placeholder="Yalnızca bu telefonda/bilgisayarda kalacak not"
                ></textarea>
                <div class="flex flex-wrap gap-2">
                  <button type="button" class="btn btn-primary btn-sm" data-vault-add>
                    Cihaza kaydet
                  </button>
                  <button type="button" class="btn btn-ghost btn-sm" data-vault-export>
                    Şifreli yedek indir
                  </button>
                </div>
              </div>
              <div data-vault-list id="device-vault-list" class="grid gap-2"></div>
              <div data-local-reader hidden class="rounded-lg border border-base-300 p-3">
                <p data-local-title class="font-semibold"></p>
                <pre data-local-body class="mt-2 whitespace-pre-wrap text-sm"></pre>
              </div>
            </div>
          </section>

          <div
            :if={@view == "all" and @import_open?}
            id="markdown-import-box"
            class="rounded-xl border border-base-300 bg-base-100 p-4"
          >
            <.form
              for={to_form(%{"title" => "", "body" => ""}, as: :markdown)}
              id="markdown-import-form"
              phx-submit="import_markdown"
              class="grid gap-3"
            >
              <.input name="markdown[title]" label="Başlık" placeholder="İsteğe bağlı" />
              <.input
                name="markdown[body]"
                type="textarea"
                label="Markdown"
                rows="8"
                placeholder="# Başlık"
                required
              />
              <button type="submit" class="btn btn-primary w-fit">Not olarak aktar</button>
            </.form>
          </div>

          <div :if={@view == "all"} id="simple-notes" class="grid gap-3">
            <p :if={@notes == []} id="simple-notes-empty" class="text-sm opacity-60">
              Henüz not yok. + ile yazmaya başlayın.
            </p>
            <article
              :for={note <- @notes}
              id={"simple-note-#{note.id}"}
              class="rounded-xl border border-base-300 bg-base-100 p-4"
            >
              <div class="flex items-start justify-between gap-3">
                <button
                  type="button"
                  id={"open-note-#{note.id}"}
                  class="min-w-0 flex-1 text-left"
                  phx-click="open"
                  phx-value-id={note.id}
                >
                  <p class="font-semibold">
                    <span :if={note.pinned} class="text-primary">📌 </span>{note.title}
                  </p>
                  <p class="mt-1 line-clamp-2 whitespace-pre-wrap text-sm opacity-70">
                    {note.body |> to_string() |> String.replace("\n", " ") |> String.slice(0, 140)}
                  </p>
                  <p :if={note.tags not in [nil, ""]} class="mt-2 text-xs opacity-60">{note.tags}</p>
                </button>
                <button
                  id={"list-pin-#{note.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click="toggle_pin"
                  phx-value-id={note.id}
                >
                  {if note.pinned, do: "Sabit", else: "Sabitle"}
                </button>
              </div>
            </article>
          </div>
        </section>
      <% end %>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp note_has_password?(user_id, note_id) do
    Content.list_blocks(user_id, note_id)
    |> Enum.any?(fn b -> b.type == "password" or b.shareable == false end)
  end
end
