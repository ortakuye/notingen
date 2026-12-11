defmodule EAnyPanelWeb.BookmarksLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Panel
  alias EAnyPanel.Panel.Bookmark

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Yer imleri")
     |> assign(:query, "")
     |> assign(:folder, "")
     |> assign(:editing, nil)
     |> assign(:form, nil)
     |> assign(:import_text, "")
     |> reload()}
  end

  def handle_event("search", %{"q" => query, "folder" => folder}, socket) do
    {:noreply, socket |> assign(query: query, folder: folder) |> reload()}
  end

  def handle_event("quick_add", %{"bookmark" => attrs}, socket) do
    attrs = Map.put(attrs, "category", attrs["folder"] || attrs["category"])

    case Panel.create_bookmark(attrs) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Yer imi eklendi.") |> reload()}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :bookmark), editing: nil)}
    end
  end

  def handle_event("edit", %{"id" => id}, socket) do
    bookmark = Panel.get_bookmark(id)

    {:noreply,
     assign(socket,
       editing: bookmark,
       form: to_form(Bookmark.changeset(bookmark, %{}), as: :bookmark)
     )}
  end

  def handle_event("close", _, socket), do: {:noreply, assign(socket, form: nil, editing: nil)}

  def handle_event("save", %{"bookmark" => attrs}, socket) do
    attrs = Map.put_new(attrs, "category", attrs["folder"])

    result =
      case socket.assigns.editing do
        nil -> Panel.create_bookmark(attrs)
        bookmark -> Panel.update_bookmark(bookmark, attrs)
      end

    case result do
      {:ok, _} ->
        {:noreply,
         socket |> assign(form: nil, editing: nil) |> put_flash(:info, "Kaydedildi.") |> reload()}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :bookmark))}
    end
  end

  def handle_event("delete", %{"id" => id}, socket) do
    if bookmark = Panel.get_bookmark(id), do: Panel.delete_bookmark(bookmark)
    {:noreply, reload(socket)}
  end

  def handle_event("import_html", %{"html" => html}, socket) do
    result = Panel.import_bookmarks_html(html)

    {:noreply,
     socket
     |> assign(:import_text, "")
     |> put_flash(:info, "İçe alınan #{result.created}, atlanan #{result.skipped}")
     |> reload()}
  end

  def handle_event("export", _, socket) do
    {:noreply,
     push_event(socket, "hub-download", %{
       name: "yer-imleri.html",
       type: "text/html;charset=utf-8",
       body: Panel.export_bookmarks_html()
     })}
  end

  defp reload(socket) do
    rows = Panel.list_bookmarks(q: socket.assigns.query, folder: socket.assigns.folder)

    socket
    |> assign(:folders, Panel.bookmark_folders())
    |> stream(:bookmarks, rows, reset: true)
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="links"
      title="Bağlantılar"
      show_fab={false}
    >
      <:actions>
        <button id="bookmark-export" type="button" class="btn btn-sm" phx-click="export">
          Dışa aktar
        </button>
        <a class="btn btn-sm" href={~p"/admin/bookmarks/export"}>HTML indir</a>
        <.link navigate={~p"/admin/links/save"} class="btn btn-sm btn-outline">
          Sayfadan kaydet
        </.link>
      </:actions>
      <p class="mb-4 text-sm opacity-70">
        Yer imleri ve bağlantı kaydetme burada. Adres yapıştırın veya paylaşım hedefinden gelin.
      </p>
      <form
        id="quick-add-form"
        phx-submit="quick_add"
        class="mb-4 grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4 sm:grid-cols-2"
      >
        <input
          class="input input-bordered w-full sm:col-span-2"
          type="url"
          name="bookmark[url]"
          placeholder="https://..."
          required
        />
        <input
          class="input input-bordered w-full"
          type="text"
          name="bookmark[title]"
          placeholder="Başlık"
          required
        />
        <input
          class="input input-bordered w-full"
          type="text"
          name="bookmark[folder]"
          placeholder="Klasör"
        />
        <input
          class="input input-bordered w-full sm:col-span-2"
          type="text"
          name="bookmark[tags]"
          placeholder="etiket1, etiket2"
        />
        <button class="btn btn-primary w-fit" type="submit">Hızlı ekle</button>
      </form>
      <form id="bookmark-search" phx-change="search" class="mb-4 grid gap-3 sm:grid-cols-2">
        <input
          class="input input-bordered w-full"
          type="search"
          name="q"
          value={@query}
          placeholder="Ara"
        />
        <select class="select select-bordered w-full" name="folder">
          <option value="">Tüm klasörler</option>
          <option :for={folder <- @folders} value={folder} selected={folder == @folder}>
            {folder}
          </option>
        </select>
      </form>
      <div :if={@form} class="mb-4 rounded-xl border border-base-300 bg-base-100 p-4">
        <.form for={@form} id="bookmark-form" phx-submit="save" class="grid gap-3">
          <.input field={@form[:title]} label="Başlık" required />
          <.input field={@form[:url]} type="url" label="URL" required />
          <.input field={@form[:folder]} label="Klasör" />
          <.input field={@form[:category]} label="Kategori" />
          <.input field={@form[:tags]} label="Etiketler" placeholder="virgülle" />
          <.input field={@form[:note]} type="textarea" label="Açıklama" />
          <div class="flex gap-2">
            <button class="btn btn-primary" type="submit">Kaydet</button>
            <button class="btn" type="button" phx-click="close">Kapat</button>
          </div>
        </.form>
      </div>
      <form
        id="bookmark-import"
        phx-submit="import_html"
        class="mb-6 rounded-xl border border-base-300 p-4"
      >
        <label class="mb-2 block text-sm font-medium" for="bookmark-html">
          Tarayıcı yer imi HTML
        </label>
        <textarea id="bookmark-html" name="html" class="textarea textarea-bordered w-full" rows="5">{@import_text}</textarea>
        <button class="btn btn-outline mt-3" type="submit">İçe al</button>
      </form>
      <div id="bookmarks" phx-update="stream" class="grid gap-3">
        <div
          id="bookmarks-empty"
          class="hidden only:block rounded-xl border border-dashed border-base-300 p-6 text-center opacity-70"
        >
          Yer imi yok.
        </div>
        <article
          :for={{dom_id, bookmark} <- @streams.bookmarks}
          id={dom_id}
          class="rounded-xl border border-base-300 bg-base-100 p-4"
        >
          <div class="flex items-start justify-between gap-2">
            <div class="min-w-0">
              <a
                href={bookmark.url}
                class="link link-primary font-semibold"
                target="_blank"
                rel="noopener noreferrer"
              >
                {bookmark.title}
              </a>
              <p class="truncate text-xs opacity-60">{bookmark.url}</p>
              <div class="mt-2 flex flex-wrap gap-1">
                <span :if={bookmark.folder not in [nil, ""]} class="badge badge-sm">
                  {bookmark.folder}
                </span>
                <span :if={bookmark.tags not in [nil, ""]} class="badge badge-outline badge-sm">
                  {bookmark.tags}
                </span>
              </div>
            </div>
            <div class="flex gap-1">
              <button
                class="btn btn-xs"
                id={"edit-bookmark-#{bookmark.id}"}
                phx-click="edit"
                phx-value-id={bookmark.id}
              >
                Düzenle
              </button>
              <button
                class="btn btn-xs btn-ghost text-error"
                phx-click="delete"
                phx-value-id={bookmark.id}
              >
                Sil
              </button>
            </div>
          </div>
        </article>
      </div>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
