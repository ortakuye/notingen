defmodule EAnyPanelWeb.DocumentsLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Documents
  alias EAnyPanel.Documents.Document

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Dosyalar")
     |> assign(:query, "")
     |> assign(:kind, "")
     |> assign(:editing, nil)
     |> assign(:form, nil)
     |> assign(:preview_html, "")
     |> assign(:files_root, Documents.root())
     |> allow_upload(:document_file,
       accept: :any,
       max_entries: 1,
       auto_upload: true,
       max_file_size: 200_000
     )
     |> reload()}
  end

  def handle_event("upload_validate", _, socket), do: {:noreply, socket}

  def handle_event("import_file", _, socket) do
    user_id = socket.assigns.current_user.id

    results =
      consume_uploaded_entries(socket, :document_file, fn %{path: path}, upload ->
        body = File.read!(path)
        name = upload.client_name
        ext = name |> Path.extname() |> String.downcase()
        kind = if ext == ".tsv", do: "tsv", else: "markdown"

        if ext in ~w(.md .markdown .txt .tsv) and String.valid?(body) do
          case Documents.save(user_id, nil, %{
                 "title" => Path.rootname(name),
                 "folder" => "",
                 "kind" => kind,
                 "body" => body
               }) do
            {:ok, _} -> {:ok, :ok}
            {:error, _} -> {:ok, :invalid}
          end
        else
          {:ok, :invalid}
        end
      end)

    message =
      if results == [:ok],
        do: "Dosya içe alındı.",
        else: "Dosya alınamadı. UTF-8 Markdown veya TSV seçin."

    {:noreply, socket |> put_flash(:info, message) |> reload()}
  end

  def handle_event("filter", %{"q" => query, "kind" => kind}, socket) do
    {:noreply, socket |> assign(query: query, kind: kind) |> reload()}
  end

  def handle_event("new", %{"kind" => kind}, socket) when kind in ~w(markdown tsv) do
    form = to_form(Document.changeset(%Document{kind: kind, folder: ""}, %{}), as: :document)

    {:noreply, assign(socket, editing: nil, form: form, preview_html: "")}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    case Documents.get(socket.assigns.current_user.id, id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Dosya bulunamadı.")}

      doc ->
        {:noreply,
         assign(socket,
           editing: doc,
           form: to_form(Document.changeset(doc, %{}), as: :document),
           preview_html: Documents.render(doc)
         )}
    end
  end

  def handle_event("close", _, socket) do
    {:noreply, assign(socket, form: nil, editing: nil, preview_html: "")}
  end

  def handle_event("validate", %{"document" => attrs}, socket) do
    base = socket.assigns.editing || %Document{}

    form =
      base |> Document.changeset(attrs) |> Map.put(:action, :validate) |> to_form(as: :document)

    preview = Documents.render_body(attrs["kind"] || base.kind, attrs["body"] || "")
    {:noreply, assign(socket, form: form, preview_html: preview)}
  end

  def handle_event("save", %{"document" => attrs}, socket) do
    id = if socket.assigns.editing, do: socket.assigns.editing.id, else: nil

    case Documents.save(socket.assigns.current_user.id, id, attrs) do
      {:ok, doc} ->
        {:noreply,
         socket
         |> assign(form: nil, editing: nil, preview_html: "")
         |> put_flash(:info, "Kaydedildi: #{doc.relative_path}")
         |> reload()}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :document))}
    end
  end

  def handle_event("delete", %{"id" => id}, socket) do
    Documents.delete(socket.assigns.current_user.id, id)
    {:noreply, socket |> put_flash(:info, "Silindi.") |> reload()}
  end

  def handle_event("import_disk", _, socket) do
    result = Documents.import_tree(socket.assigns.current_user.id)

    {:noreply,
     socket
     |> put_flash(
       :info,
       "Disk: yeni #{result.created}, güncellenen #{result.updated}, aynı #{result.same}"
     )
     |> reload()}
  end

  def handle_event("export_disk", _, socket) do
    Documents.export_tree(socket.assigns.current_user.id)
    {:noreply, put_flash(socket, :info, "Dosyalar diske yazıldı.")}
  end

  defp reload(socket) do
    docs =
      Documents.list(socket.assigns.current_user.id,
        kind: socket.assigns.kind,
        q: socket.assigns.query
      )

    stream(socket, :documents, docs, reset: true)
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="documents" title="Dosyalar">
      <:actions>
        <button
          id="new-markdown"
          class="btn btn-primary btn-sm"
          phx-click="new"
          phx-value-kind="markdown"
        >
          Yeni Markdown
        </button>
        <button id="new-tsv" class="btn btn-outline btn-sm" phx-click="new" phx-value-kind="tsv">
          Yeni TSV
        </button>
      </:actions>
      <p class="mb-3 text-sm opacity-70">
        Hub notları ve panel notları duruyor. Bu liste şifreli veritabanında tutulur ve
        <code id="files-root">{@files_root}</code>
        altına gerçek <code>.md</code>
        / <code>.tsv</code>
        dosyası olarak yazılır.
      </p>
      <div class="mb-4 flex flex-wrap gap-2">
        <button id="import-files" class="btn btn-sm" phx-click="import_disk">Diskten içe al</button>
        <button id="export-files" class="btn btn-sm" phx-click="export_disk">Aynayı yaz</button>
      </div>
      <.form
        for={to_form(%{})}
        id="document-upload"
        phx-change="upload_validate"
        phx-submit="import_file"
        class="mb-4 flex flex-wrap items-center gap-3 rounded-xl border border-base-300 p-4"
      >
        <.live_file_input upload={@uploads.document_file} class="file-input max-w-full" />
        <button
          id="import-document-file"
          class="btn btn-outline btn-sm"
          type="submit"
          disabled={
            @uploads.document_file.entries == [] or
              Enum.any?(@uploads.document_file.entries, &(not &1.done?))
          }
        >
          Dosyadan içe al
        </button>
      </.form>
      <form id="document-filter" phx-change="filter" class="mb-4 grid gap-3 sm:grid-cols-2">
        <input
          type="search"
          name="q"
          value={@query}
          placeholder="Başlık veya içerik"
          class="input input-bordered w-full"
        />
        <select name="kind" class="select select-bordered w-full">
          <option value="" selected={@kind == ""}>Tümü</option>
          <option value="markdown" selected={@kind == "markdown"}>Markdown</option>
          <option value="tsv" selected={@kind == "tsv"}>TSV</option>
        </select>
      </form>
      <div :if={@form} class="mb-6 rounded-xl border border-base-300 bg-base-100 p-4">
        <.form
          for={@form}
          id="document-form"
          phx-change="validate"
          phx-submit="save"
          class="grid gap-3"
        >
          <.input field={@form[:title]} label="Başlık" required />
          <.input field={@form[:folder]} label="Klasör" placeholder="sunucu" />
          <.input
            field={@form[:kind]}
            type="select"
            label="Tür"
            options={[{"Markdown", "markdown"}, {"TSV tablo", "tsv"}]}
          />
          <.input field={@form[:body]} type="textarea" label="İçerik" rows="12" />
          <div class="flex gap-2">
            <button class="btn btn-primary" type="submit">Kaydet</button>
            <button class="btn" type="button" phx-click="close">Kapat</button>
          </div>
        </.form>
        <div id="document-preview" class="prose mt-4 max-w-none overflow-x-auto">
          {raw(@preview_html)}
        </div>
      </div>
      <div id="documents" phx-update="stream" class="grid gap-3">
        <div
          id="documents-empty"
          class="hidden only:block rounded-xl border border-dashed border-base-300 p-6 text-center opacity-70"
        >
          Henüz dosya yok.
        </div>
        <article
          :for={{dom_id, doc} <- @streams.documents}
          id={dom_id}
          class="rounded-xl border border-base-300 bg-base-100 p-4"
        >
          <div class="flex flex-wrap items-start justify-between gap-2">
            <div>
              <h2 class="font-semibold">{doc.title}</h2>
              <p class="text-xs opacity-60">
                {doc.folder}/{doc.relative_path}
              </p>
            </div>
            <div class="flex gap-2">
              <a
                class="btn btn-xs"
                id={"download-#{doc.id}"}
                href={~p"/admin/documents/#{doc.id}/download"}
              >
                İndir
              </a>
              <button class="btn btn-xs" id={"edit-#{doc.id}"} phx-click="edit" phx-value-id={doc.id}>
                Düzenle
              </button>
              <button class="btn btn-xs btn-ghost text-error" phx-click="delete" phx-value-id={doc.id}>
                Sil
              </button>
            </div>
          </div>
        </article>
      </div>
    </.toolkit>
    """
  end
end
