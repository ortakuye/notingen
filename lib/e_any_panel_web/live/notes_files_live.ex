defmodule EAnyPanelWeb.NotesFilesLive do
  @moduledoc "Markdown dosya yöneticisi: çoklu depolama, GitHub, DOX, yerel aç/kaydet."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Notes
  alias EAnyPanel.Notes.{Dox, Storage}
  alias EAnyPanelWeb.MobileShell

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user
    settings = Notes.get_settings(user.id)

    {:ok,
     socket
     |> assign(
       page_title: "Dosyalar",
       nav_active: "files",
       settings: settings,
       settings_form: settings_form(settings),
       notes: Notes.list_notes(user.id),
       trash: false,
       query: "",
       folder: nil,
       note: nil,
       editor_mode: "visual",
       conflict: nil,
       show_settings: false,
       new_targets: settings.default_targets,
       staged_body: nil,
       show_props: false,
       show_extra_dates: false,
       pending_desktop: []
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    user_id = socket.assigns.current_scope.user.id

    socket =
      case params do
        %{"note" => id} ->
          note = Notes.get_note(user_id, id)
          assign(socket, note: note, page_title: (note && note.title) || "Dosyalar")

        %{"trash" => "1"} ->
          assign(socket,
            trash: true,
            notes: Notes.list_notes(user_id, trash: true),
            note: nil
          )

        _ ->
          assign(socket,
            trash: false,
            notes: Notes.list_notes(user_id, q: socket.assigns.query),
            note: socket.assigns[:note]
          )
      end

    {:noreply, refresh_pending(socket)}
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    user_id = socket.assigns.current_scope.user.id

    {:noreply,
     assign(socket,
       query: q,
       notes: Notes.list_notes(user_id, q: q, trash: socket.assigns.trash)
     )}
  end

  def handle_event("new_note", params, socket) do
    user_id = socket.assigns.current_scope.user.id
    targets = Storage.normalize_targets(params["targets"] || socket.assigns.new_targets)

    {:ok, note} =
      Notes.create_note(user_id, %{
        "title" => params["title"] || "Yeni not",
        "folder_path" => params["folder"] || "",
        "body" => params["body"] || "",
        "storage_targets" => targets
      })

    {:noreply,
     socket
     |> put_flash(:info, "Not oluşturuldu")
     |> push_patch(to: ~p"/admin/notingen/dosyalar?note=#{note.id}")}
  end

  def handle_event("open_note", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/notingen/dosyalar?note=#{id}")}
  end

  def handle_event("autosave_note", params, socket), do: handle_event("autosave", params, socket)

  def handle_event("autosave", %{"body" => body} = params, socket) do
    note = socket.assigns.note

    cond do
      is_nil(note) ->
        {:noreply, socket}

      Storage.server_selected?(note.storage_targets) ->
        case Notes.save_note(socket.assigns.current_scope.user.id, note.id, %{
               "body" => body,
               "title" => params["title"] || note.title
             }) do
          {:ok, updated} ->
            {:noreply,
             socket
             |> assign(
               note: updated,
               notes: Notes.list_notes(socket.assigns.current_scope.user.id)
             )
             |> push_event("note-editor:saved", %{})}

          {:error, _} ->
            {:noreply, put_flash(socket, :error, "Kayıt başarısız")}
        end

      true ->
        # Server not selected: do not persist body on server; stage for local/GitHub save.
        {:noreply,
         socket
         |> assign(staged_body: body)
         |> push_event("md-local:stage", %{
           note_uid: note.note_uid,
           body: body,
           targets: note.storage_targets
         })}
    end
  end

  def handle_event("save_note", params, socket) do
    note = socket.assigns.note
    user_id = socket.assigns.current_scope.user.id
    body = params["body"] || socket.assigns.staged_body || Notes.readable_body(note) || ""

    targets =
      params
      |> Map.get("storage_targets", note.storage_targets)
      |> Storage.normalize_targets()

    case Notes.save_note(user_id, note.id, %{
           "body" => body,
           "title" => params["title"] || note.title,
           "storage_targets" => targets,
           "folder_path" => params["folder_path"] || note.folder_path,
           "filename" => params["filename"] || note.filename,
           "local_path_hint" => params["local_path_hint"] || note.local_path_hint,
           "github_owner" => params["github_owner"] || note.github_owner,
           "github_repo" => params["github_repo"] || note.github_repo,
           "github_path" => params["github_path"] || note.github_path
         }) do
      {:ok, updated} ->
        {:noreply,
         socket
         |> assign(note: updated, notes: Notes.list_notes(user_id))
         |> put_flash(:info, sync_flash(updated))
         |> push_event("md-local:write", %{
           note_uid: updated.note_uid,
           body: body,
           filename: updated.filename,
           targets: updated.storage_targets,
           path_hint: updated.local_path_hint
         })
         |> push_event("note-editor:saved", %{})}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kaydedilemedi")}
    end
  end

  def handle_event("toggle_new_target", %{"t" => t}, socket) do
    {:noreply, assign(socket, new_targets: toggle_target(socket.assigns.new_targets, t))}
  end

  def handle_event("set_targets", params, socket) do
    targets =
      params
      |> Map.get("targets", %{})
      |> Map.keys()
      |> Storage.normalize_targets()

    note = socket.assigns.note

    if note do
      body = socket.assigns.staged_body || Notes.readable_body(note) || ""

      case Notes.save_note(socket.assigns.current_scope.user.id, note.id, %{
             "storage_targets" => targets,
             "body" => body
           }) do
        {:ok, updated} ->
          {:noreply, assign(socket, note: updated, new_targets: targets)}

        _ ->
          {:noreply, assign(socket, new_targets: targets)}
      end
    else
      {:noreply, assign(socket, new_targets: targets)}
    end
  end

  def handle_event("trash", _, socket) do
    note = socket.assigns.note
    {:ok, _} = Notes.soft_delete(socket.assigns.current_scope.user.id, note.id)

    {:noreply,
     socket
     |> put_flash(:info, "Çöp kutusuna alındı")
     |> push_patch(to: ~p"/admin/notingen/dosyalar")}
  end

  def handle_event("restore", %{"id" => id}, socket) do
    {:ok, _} = Notes.restore(socket.assigns.current_scope.user.id, id)

    {:noreply,
     socket
     |> put_flash(:info, "Geri yüklendi")
     |> push_patch(to: ~p"/admin/notingen/dosyalar?trash=1")}
  end

  def handle_event("sync_now", _, socket) do
    note = socket.assigns.note
    user_id = socket.assigns.current_scope.user.id
    body = Notes.readable_body(note) || ""

    case Notes.sync_note(user_id, note.id, body: body) do
      {:ok, updated} ->
        _ = Notes.process_pending_jobs(user_id)

        {:noreply,
         socket
         |> assign(note: updated)
         |> put_flash(:info, "Senkron denendi")
         |> refresh_pending()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Senkron hata: #{inspect(reason)}")}
    end
  end

  def handle_event("resolve_conflict", %{"choice" => choice}, socket) do
    note = socket.assigns.note

    case Notes.resolve_conflict(socket.assigns.current_scope.user.id, note.id, choice) do
      {:ok, updated} ->
        {:noreply,
         socket
         |> assign(note: updated, conflict: nil)
         |> put_flash(:info, "Çakışma çözüldü: #{choice}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, inspect(reason))}
    end
  end

  def handle_event("ensure_dox", _, socket) do
    note = socket.assigns.note
    folder = (note && note.folder_path) || ""

    case Dox.ensure_agents(socket.assigns.current_scope.user.id, folder) do
      {:ok, agents} ->
        {:noreply,
         socket
         |> put_flash(:info, "AGENTS.md hazır")
         |> push_patch(to: ~p"/admin/notingen/dosyalar?note=#{agents.id}")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "DOX oluşturulamadı")}
    end
  end

  def handle_event("toggle_settings", _, socket) do
    {:noreply, assign(socket, show_settings: !socket.assigns.show_settings)}
  end

  def handle_event("toggle_props", _, socket) do
    {:noreply, assign(socket, show_props: !socket.assigns.show_props)}
  end

  def handle_event("toggle_extra_dates", _, socket) do
    {:noreply, assign(socket, show_extra_dates: !socket.assigns.show_extra_dates)}
  end

  def handle_event("save_dates", %{"dates" => dates}, socket) do
    note = socket.assigns.note
    user_id = socket.assigns.current_scope.user.id

    attrs = %{
      "document_date" => empty_to_nil(dates["document_date"]),
      "due_at" => parse_istanbul_dt(dates["due_at"]),
      "completed_at" => parse_istanbul_dt(dates["completed_at"]),
      "reminder_at" => parse_istanbul_dt(dates["reminder_at"]),
      "workflow_status" => dates["workflow_status"],
      "priority" => dates["priority"],
      "customer" => dates["customer"],
      "project" => dates["project"],
      "body" => socket.assigns.staged_body || Notes.readable_body(note) || ""
    }

    case Notes.set_dates(user_id, note.id, attrs) do
      {:ok, updated} ->
        {:noreply, assign(socket, note: updated) |> put_flash(:info, "Tarihler güncellendi")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Tarih kaydı başarısız")}
    end
  end

  def handle_event("mark_done", _, socket) do
    note = socket.assigns.note

    case Notes.complete_note(socket.assigns.current_scope.user.id, note.id) do
      {:ok, updated} ->
        {:noreply,
         assign(socket, note: updated) |> put_flash(:info, "Tamamlandı · gerçekleşme dolduruldu")}

      _ ->
        {:noreply, put_flash(socket, :error, "Tamamlanamadı")}
    end
  end

  def handle_event("reopen_note", _, socket) do
    note = socket.assigns.note

    case Notes.reopen_note(socket.assigns.current_scope.user.id, note.id) do
      {:ok, updated} ->
        {:noreply, assign(socket, note: updated) |> put_flash(:info, "Yeniden açıldı")}

      _ ->
        {:noreply, put_flash(socket, :error, "Açılamadı")}
    end
  end

  def handle_event("save_settings", %{"settings" => attrs}, socket) do
    user_id = socket.assigns.current_scope.user.id

    targets =
      attrs
      |> Map.get("default_targets", %{})
      |> Map.keys()
      |> Storage.normalize_targets()

    attrs =
      attrs
      |> Map.put("default_targets", targets)
      |> then(fn a ->
        if a["github_token"] in [nil, ""], do: Map.delete(a, "github_token"), else: a
      end)

    case Notes.update_settings(user_id, attrs) do
      {:ok, settings} ->
        {:noreply,
         socket
         |> assign(
           settings: settings,
           settings_form: settings_form(settings),
           show_settings: false
         )
         |> put_flash(:info, "Depolama ayarları kaydedildi")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Ayarlar kaydedilemedi")}
    end
  end

  def handle_event("local_opened", %{"name" => name, "body" => body, "path" => path}, socket) do
    user_id = socket.assigns.current_scope.user.id
    targets = Storage.normalize_targets(socket.assigns.new_targets ++ ["desktop"])

    {:ok, note} =
      Notes.create_note(user_id, %{
        "title" => Path.rootname(name),
        "filename" => name,
        "body" => body,
        "storage_targets" => targets,
        "local_path_hint" => path
      })

    {:noreply,
     socket
     |> put_flash(:info, "Yerel dosya bağlandı (kopya sunucuya yalnızca hedef seçiliyse)")
     |> push_patch(to: ~p"/admin/notingen/dosyalar?note=#{note.id}")}
  end

  def handle_event("desktop_ack", %{"note_uid" => uid, "ok" => true}, socket) do
    user_id = socket.assigns.current_scope.user.id

    if note = Notes.get_note(user_id, uid) do
      {:ok, updated} =
        Notes.save_note(user_id, note.id, %{
          "body" => Notes.readable_body(note) || "",
          "sync_status" =>
            if("github" in note.storage_targets and note.sync_status == "error",
              do: note.sync_status,
              else: "current"
            )
        })

      {:noreply,
       assign(socket,
         note:
           if(socket.assigns.note && socket.assigns.note.id == updated.id,
             do: updated,
             else: socket.assigns.note
           )
       )}
    else
      {:noreply, socket}
    end
  end

  def handle_event("desktop_ack", _, socket), do: {:noreply, socket}

  defp empty_to_nil(nil), do: nil
  defp empty_to_nil(""), do: nil
  defp empty_to_nil(v), do: v

  defp parse_istanbul_dt(nil), do: nil
  defp parse_istanbul_dt(""), do: nil

  defp parse_istanbul_dt(value) do
    case EAnyPanel.LocalTime.from_istanbul_input(value) do
      {:ok, dt} -> dt
      :error -> nil
    end
  end

  defp refresh_pending(socket) do
    user_id = socket.assigns.current_scope.user.id
    _ = Notes.process_pending_jobs(user_id)
    assign(socket, pending_desktop: [])
  end

  defp settings_form(settings) do
    to_form(
      %{
        "default_targets" => Map.new(settings.default_targets, &{&1, "true"}),
        "auto_sync" => settings.auto_sync,
        "github_default_owner" => settings.github_default_owner || "",
        "github_default_repo" => settings.github_default_repo || "",
        "github_default_branch" => settings.github_default_branch || "main",
        "github_notes_root" => settings.github_notes_root || "Notlar",
        "github_token" => "",
        "dox_enabled" => settings.dox_enabled
      },
      as: :settings
    )
  end

  defp sync_flash(note) do
    targets = Enum.join(note.storage_targets, ", ")
    "Kaydedildi · hedefler: #{targets} · durum: #{note.sync_status}"
  end

  defp status_dot("current"), do: "🟢"
  defp status_dot("pending"), do: "🟡"
  defp status_dot("syncing"), do: "🔵"
  defp status_dot("error"), do: "🔴"
  defp status_dot("conflict"), do: "🟠"
  defp status_dot(_), do: "⚪"

  @impl true
  def render(assigns) do
    ~H"""
    <MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="files"
      title="Dosyalar"
      show_fab={false}
      compact_header={true}
    >
      <div
        id="notes-files"
        class="ntg-files grid gap-3 lg:grid-cols-[14rem_minmax(0,1fr)_minmax(0,1.2fr)]"
        phx-hook="LocalMarkdown"
      >
        <aside class="ntg-files-nav rounded-2xl border border-base-300/60 bg-base-100/70 p-3 text-sm">
          <.link patch={~p"/admin/notingen/dosyalar"} class="block py-1.5 font-medium">
            Son notlar
          </.link>
          <.link navigate={~p"/admin/notingen/takvim"} class="block py-1.5 opacity-80">Takvim</.link>
          <.link patch={~p"/admin/notingen/dosyalar?trash=1"} class="block py-1.5 opacity-80">
            Çöp kutusu
          </.link>
          <button
            type="button"
            id="files-open-local"
            class="btn btn-ghost btn-sm w-full justify-start mt-2"
            data-local-open
          >
            Bilgisayardan aç
          </button>
          <button
            type="button"
            id="files-toggle-settings"
            class="btn btn-ghost btn-sm w-full justify-start"
            phx-click="toggle_settings"
          >
            Depolama ayarları
          </button>
          <.link navigate={~p"/admin/notingen"} class="block py-1.5 mt-3 opacity-70">← Notlar</.link>
        </aside>

        <section class="ntg-files-list rounded-2xl border border-base-300/60 bg-base-100/70 p-3 min-h-[20rem]">
          <form id="files-search" phx-change="search" class="mb-3">
            <input
              type="search"
              name="q"
              value={@query}
              placeholder="Ara…"
              class="input input-bordered input-sm w-full"
              id="files-search-input"
            />
          </form>

          <form id="files-new" phx-submit="new_note" class="mb-3 flex gap-2">
            <input
              type="text"
              name="title"
              placeholder="Yeni not başlığı"
              class="input input-bordered input-sm flex-1"
              id="files-new-title"
            />
            <button type="submit" class="btn btn-primary btn-sm" id="files-new-submit">＋</button>
          </form>

          <div class="mb-3 flex flex-wrap gap-2 text-xs" id="files-target-defaults">
            <%= for t <- Storage.first_class() do %>
              <button
                type="button"
                id={"target-default-#{t}"}
                phx-click="toggle_new_target"
                phx-value-t={t}
                class={[
                  "btn btn-xs",
                  t in @new_targets && "btn-primary",
                  t not in @new_targets && "btn-ghost"
                ]}
              >
                {if(t in @new_targets, do: "✓ ", else: "")}{Storage.label(t)}
              </button>
            <% end %>
            <span class="opacity-50">Drive/OneDrive: sonraki sürüm</span>
          </div>

          <ul id="files-note-list" class="space-y-1">
            <%= for n <- @notes do %>
              <li>
                <button
                  type="button"
                  id={"file-note-#{n.id}"}
                  phx-click="open_note"
                  phx-value-id={n.id}
                  class={[
                    "w-full text-left rounded-xl px-3 py-2 hover:bg-base-200/80",
                    @note && @note.id == n.id && "bg-base-200"
                  ]}
                >
                  <span class="mr-1">{status_dot(n.sync_status)}</span>
                  <span class="font-medium">{n.title}</span>
                  <span class="block text-xs opacity-60">
                    {n.folder_path}/{n.filename} · {Enum.join(n.storage_targets, "+")}
                  </span>
                </button>
                <%= if @trash do %>
                  <button
                    type="button"
                    class="btn btn-ghost btn-xs"
                    phx-click="restore"
                    phx-value-id={n.id}
                    id={"restore-#{n.id}"}
                  >
                    Geri yükle
                  </button>
                <% end %>
              </li>
            <% end %>
          </ul>
        </section>

        <section class="ntg-files-editor rounded-2xl border border-base-300/60 bg-base-100/70 p-3 min-h-[24rem]">
          <%= if @show_settings do %>
            <.form
              for={@settings_form}
              id="storage-settings-form"
              phx-submit="save_settings"
              class="space-y-3"
            >
              <h2 class="font-semibold">Depolama ayarları</h2>
              <p class="text-sm opacity-70">GitHub PAT yalnızca Contents yazma için; loglanmaz.</p>
              <div class="flex flex-wrap gap-2 text-sm">
                <%= for t <- Storage.first_class() do %>
                  <label class="flex items-center gap-1">
                    <input
                      type="checkbox"
                      name={"settings[default_targets][#{t}]"}
                      value="true"
                      checked={t in @settings.default_targets}
                      id={"settings-target-#{t}"}
                    />
                    {Storage.label(t)}
                  </label>
                <% end %>
              </div>
              <.input field={@settings_form[:github_default_owner]} label="GitHub owner" />
              <.input field={@settings_form[:github_default_repo]} label="GitHub repo" />
              <.input field={@settings_form[:github_default_branch]} label="Branch" />
              <.input field={@settings_form[:github_notes_root]} label="Notlar kök klasörü" />
              <.input
                field={@settings_form[:github_token]}
                type="password"
                label="GitHub token (boş = değiştirme)"
              />
              <button type="submit" class="btn btn-primary btn-sm" id="storage-settings-save">
                Kaydet
              </button>
            </.form>
          <% else %>
            <%= if @note do %>
              <div class="flex flex-wrap items-center gap-2 mb-2">
                <h2 class="font-semibold flex-1 truncate">{@note.title}</h2>
                <span class="text-xs">{status_dot(@note.sync_status)} {@note.sync_status}</span>
                <button
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click="toggle_props"
                  id="note-toggle-props"
                >
                  Özellikler
                </button>
                <button
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click="sync_now"
                  id="note-sync-now"
                >
                  Senkron
                </button>
                <button
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click="ensure_dox"
                  id="note-ensure-dox"
                >
                  DOX
                </button>
                <button type="button" class="btn btn-ghost btn-xs" phx-click="trash" id="note-trash">
                  Çöp
                </button>
                <button
                  type="button"
                  class="btn btn-ghost btn-xs"
                  data-local-save-as
                  id="note-save-as"
                >
                  Farklı kaydet
                </button>
              </div>

              <%= if @show_props do %>
                <form
                  id="note-dates-form"
                  phx-submit="save_dates"
                  class="mb-3 rounded-xl border border-base-300/50 p-3 space-y-2 text-sm"
                >
                  <p class="text-xs opacity-70">
                    Girişte tek tarih dolar (belge tarihi = bugün). Vade ve gerçekleşmeyi yalnızca ayırmak istediğinde doldur.
                  </p>
                  <label class="block">
                    <span class="opacity-60 text-xs">Belge tarihi</span>
                    <input
                      type="date"
                      name="dates[document_date]"
                      id="note-document-date"
                      value={@note.document_date && Date.to_iso8601(@note.document_date)}
                      class="input input-bordered input-sm w-full"
                    />
                  </label>
                  <p class="text-xs opacity-50">
                    Kayıt: {EAnyPanel.LocalTime.format(@note.inserted_at)} (otomatik, sürüklenmez)
                  </p>
                  <button
                    type="button"
                    class="btn btn-ghost btn-xs"
                    phx-click="toggle_extra_dates"
                    id="toggle-extra-dates"
                  >
                    {if @show_extra_dates, do: "Ek tarihleri gizle", else: "Vade / gerçekleşme ayır"}
                  </button>
                  <%= if @show_extra_dates or @note.due_at or @note.completed_at do %>
                    <label class="block">
                      <span class="opacity-60 text-xs">Vade</span>
                      <input
                        type="datetime-local"
                        name="dates[due_at]"
                        id="note-due-at"
                        value={EAnyPanel.LocalTime.to_istanbul_input(@note.due_at)}
                        class="input input-bordered input-sm w-full"
                      />
                    </label>
                    <label class="block">
                      <span class="opacity-60 text-xs">Gerçekleşme</span>
                      <input
                        type="datetime-local"
                        name="dates[completed_at]"
                        id="note-completed-at"
                        value={EAnyPanel.LocalTime.to_istanbul_input(@note.completed_at)}
                        class="input input-bordered input-sm w-full"
                      />
                    </label>
                  <% end %>
                  <div class="grid grid-cols-2 gap-2">
                    <label class="block">
                      <span class="opacity-60 text-xs">Durum</span>
                      <select
                        name="dates[workflow_status]"
                        id="note-workflow-status"
                        class="select select-bordered select-sm w-full"
                      >
                        <%= for s <- ~w(note planned open in_progress waiting done cancelled archived) do %>
                          <option value={s} selected={@note.workflow_status == s}>{s}</option>
                        <% end %>
                      </select>
                    </label>
                    <label class="block">
                      <span class="opacity-60 text-xs">Öncelik</span>
                      <select
                        name="dates[priority]"
                        id="note-priority"
                        class="select select-bordered select-sm w-full"
                      >
                        <%= for p <- ~w(low normal high urgent) do %>
                          <option value={p} selected={@note.priority == p}>{p}</option>
                        <% end %>
                      </select>
                    </label>
                  </div>
                  <input
                    type="text"
                    name="dates[customer]"
                    id="note-customer"
                    value={@note.customer}
                    placeholder="Müşteri"
                    class="input input-bordered input-sm w-full"
                  />
                  <input
                    type="text"
                    name="dates[project]"
                    id="note-project"
                    value={@note.project}
                    placeholder="Proje"
                    class="input input-bordered input-sm w-full"
                  />
                  <div class="flex flex-wrap gap-2">
                    <button type="submit" class="btn btn-primary btn-xs" id="note-dates-save">
                      Kaydet
                    </button>
                    <button
                      type="button"
                      class="btn btn-ghost btn-xs"
                      phx-click="mark_done"
                      id="note-mark-done"
                    >
                      Tamamlandı
                    </button>
                    <button
                      type="button"
                      class="btn btn-ghost btn-xs"
                      phx-click="reopen_note"
                      id="note-reopen"
                    >
                      Yeniden aç
                    </button>
                    <.link
                      navigate={~p"/admin/notingen/takvim?note=#{@note.id}"}
                      class="btn btn-ghost btn-xs"
                      id="note-show-calendar"
                    >
                      Takvimde göster
                    </.link>
                  </div>
                  <%= if metrics = EAnyPanel.Notes.Dates.completion_metrics(@note) do %>
                    <p class="text-xs opacity-70" id="note-completion-metrics">
                      <%= cond do %>
                        <% metrics.on_time? and metrics.days_early > 0 -> %>
                          {metrics.days_early} gün erken tamamlandı
                        <% metrics.on_time? -> %>
                          Zamanında tamamlandı
                        <% true -> %>
                          {metrics.days_late} gün geç tamamlandı
                      <% end %>
                    </p>
                  <% end %>
                  <%= if EAnyPanel.Notes.Dates.overdue?(@note) do %>
                    <p class="text-xs text-error" id="note-overdue-badge">
                      Gecikmiş (hesaplanan; durumu değiştirmez)
                    </p>
                  <% end %>
                </form>
              <% else %>
                <p class="text-xs opacity-60 mb-2" id="note-date-chip">
                  📅 {@note.document_date && Calendar.strftime(@note.document_date, "%d.%m.%Y")}
                  <%= if @note.due_at do %>
                    · vade {EAnyPanel.LocalTime.format(@note.due_at)}
                  <% end %>
                </p>
              <% end %>

              <form
                id="note-targets-form"
                phx-change="set_targets"
                class="flex flex-wrap gap-2 text-xs mb-3"
              >
                <%= for t <- Storage.first_class() do %>
                  <label class="flex items-center gap-1">
                    <input
                      type="checkbox"
                      name={"targets[#{t}]"}
                      value="true"
                      checked={t in @note.storage_targets}
                      id={"note-target-#{t}"}
                    />
                    {Storage.label(t)}
                  </label>
                <% end %>
              </form>

              <%= if not Storage.server_selected?(@note.storage_targets) do %>
                <p class="text-xs text-warning mb-2" id="no-server-body-hint">
                  Sunucu seçili değil: gövde sunucuya yazılmaz. Kaydet GitHub/yerel hedeflere gider.
                </p>
              <% end %>

              <form id="md-note-form" phx-submit="save_note">
                <input type="hidden" name="title" value={@note.title} />
                <input
                  type="hidden"
                  name="body"
                  id="md-note-body-hidden"
                  value={@staged_body || Notes.readable_body(@note) || ""}
                />
                <div class="note-editor-wrap relative mt-2 min-w-0" id={"md-editor-shell-#{@note.id}"}>
                  <div data-editor-modes class="note-editor-modes" role="tablist">
                    <button
                      type="button"
                      data-mode="visual"
                      class="mode-btn is-active"
                      id="md-mode-visual"
                    >
                      Yazı
                    </button>
                    <button type="button" data-mode="source" class="mode-btn" id="md-mode-source">
                      Kaynak
                    </button>
                    <button type="button" data-mode="preview" class="mode-btn" id="md-mode-preview">
                      Önizleme
                    </button>
                  </div>
                  <div data-editor-toolbar class="note-editor-toolbar" role="toolbar">
                    <button type="button" class="toolbar-btn" data-cmd="h1">H1</button>
                    <button type="button" class="toolbar-btn" data-cmd="bold">B</button>
                    <button type="button" class="toolbar-btn" data-cmd="italic">I</button>
                    <button type="button" class="toolbar-btn" data-cmd="todo">Todo</button>
                    <button type="button" class="toolbar-btn" data-cmd="bullet">Liste</button>
                  </div>
                  <div
                    id={"md-editor-#{@note.id}"}
                    phx-hook="NoteEditor"
                    phx-update="ignore"
                    data-markdown={@staged_body || Notes.readable_body(@note) || ""}
                    data-title={@note.title}
                    class="note-editor-host min-h-[16rem]"
                  >
                  </div>
                  <textarea data-editor-source class="note-editor-source" hidden spellcheck="false"></textarea>
                  <div data-editor-preview class="note-editor-preview prose max-w-none p-3" hidden>
                  </div>
                  <div data-slash-menu hidden class="slash-menu"></div>
                </div>
                <button type="submit" class="btn btn-primary btn-sm mt-2" id="md-note-save">
                  Kaydet
                </button>
              </form>

              <dl class="mt-4 text-xs grid grid-cols-2 gap-2 opacity-80">
                <div>
                  <dt class="opacity-60">note_uid</dt>
                  <dd class="font-mono truncate">{@note.note_uid}</dd>
                </div>
                <div>
                  <dt class="opacity-60">revision</dt>
                  <dd>{@note.revision}</dd>
                </div>
                <div>
                  <dt class="opacity-60">hash</dt>
                  <dd class="font-mono truncate">{@note.content_hash}</dd>
                </div>
                <div>
                  <dt class="opacity-60">GitHub</dt>
                  <dd class="truncate">
                    <%= if @note.github_path do %>
                      {@note.github_owner}/{@note.github_repo}/{@note.github_path}
                    <% else %>
                      —
                    <% end %>
                  </dd>
                </div>
              </dl>

              <%= if @note.sync_status == "conflict" do %>
                <div id="conflict-panel" class="mt-3 flex flex-wrap gap-2">
                  <button
                    type="button"
                    class="btn btn-sm"
                    phx-click="resolve_conflict"
                    phx-value-choice="local"
                  >
                    Yerel
                  </button>
                  <button
                    type="button"
                    class="btn btn-sm"
                    phx-click="resolve_conflict"
                    phx-value-choice="remote"
                  >
                    GitHub
                  </button>
                  <button
                    type="button"
                    class="btn btn-sm"
                    phx-click="resolve_conflict"
                    phx-value-choice="merge"
                  >
                    Birleştir
                  </button>
                  <button
                    type="button"
                    class="btn btn-sm"
                    phx-click="resolve_conflict"
                    phx-value-choice="keep_both"
                  >
                    İkisini sakla
                  </button>
                </div>
              <% end %>
            <% else %>
              <p class="opacity-60 text-sm">
                Soldan bir not seçin veya yeni oluşturun. Bilgisayardan .md açabilirsiniz.
              </p>
            <% end %>
          <% end %>
        </section>
      </div>
    </MobileShell.shell>
    """
  end

  defp toggle_target(list, t) do
    if t in list, do: List.delete(list, t), else: list ++ [t]
  end
end
