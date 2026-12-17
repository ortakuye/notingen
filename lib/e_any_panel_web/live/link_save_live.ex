defmodule EAnyPanelWeb.LinkSaveLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Content, LinkPreview}

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Bağlantı kaydet")
     |> assign(:url, "")
     |> assign(:title, "")
     |> assign(:description, "")
     |> assign(:folder, "")
     |> assign(:tags, "")
     |> assign(:fetching, false)
     |> assign(:bookmarklet, bookmarklet())}
  end

  def handle_params(params, _uri, socket) do
    url = blank(params["url"]) || url_in(params["text"])
    title = params["title"] || ""
    description = if url_in(params["text"]), do: "", else: params["text"] || ""

    # Share / bookmarklet → same capture pipeline as Notlar (yapıştır-yakala).
    if url do
      q =
        %{"url" => url, "title" => title, "view" => "links"}
        |> Enum.reject(fn {_k, v} -> v in [nil, ""] end)
        |> Map.new()

      {:noreply, push_navigate(socket, to: ~p"/admin/notingen?#{q}")}
    else
      {:noreply,
       assign(socket, url: url || "", title: title, description: description, fetching: false)}
    end
  end

  def handle_info({:fetch_preview, url}, socket) do
    if socket.assigns.url == url do
      case LinkPreview.fetch(url) do
        {:ok, preview} ->
          {:noreply,
           assign(socket,
             fetching: false,
             title: blank(socket.assigns.title) || preview.title || "",
             description: blank(socket.assigns.description) || preview.description || ""
           )}

        _ ->
          {:noreply, assign(socket, fetching: false)}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("change", params, socket) do
    link = params["link"] || %{}

    {:noreply,
     assign(socket,
       url: link["url"] || "",
       title: link["title"] || "",
       description: link["description"] || "",
       folder: link["folder"] || "",
       tags: link["tags"] || ""
     )}
  end

  def handle_event("fetch", _, socket) do
    case LinkPreview.fetch(socket.assigns.url) do
      {:ok, preview} ->
        {:noreply,
         assign(socket,
           title: preview.title || socket.assigns.title,
           description: preview.description || socket.assigns.description
         )}

      _ ->
        {:noreply, put_flash(socket, :error, "Başlık alınamadı. Elle yazabilirsiniz.")}
    end
  end

  def handle_event("save", %{"link" => link}, socket) do
    attrs = %{
      "url" => link["url"],
      "title" => blank(link["title"]) || link["url"],
      "note" => link["description"],
      "folder" => link["folder"] || "",
      "category" => link["folder"] || "",
      "tags" => link["tags"] || ""
    }

    case Content.add_link_block(socket.assigns.current_user.id, attrs) do
      {:ok, _block} ->
        {:noreply,
         socket
         |> put_flash(:info, "NOTINGEN bağlantılara kaydedildi")
         |> push_navigate(to: ~p"/admin/notingen?view=links")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Bağlantı kaydedilemedi. http(s) adres olmalı.")}
    end
  end

  defp bookmarklet do
    base = EAnyPanelWeb.Endpoint.url() <> "/admin/notingen"

    "javascript:(function(){var u=encodeURIComponent(location.href);var t=encodeURIComponent(document.title);window.open(" <>
      Jason.encode!(base) <> "+'?url='+u+'&title='+t);})();"
  end

  defp blank(nil), do: nil
  defp blank(""), do: nil
  defp blank(value), do: value

  defp url_in(text) when is_binary(text) do
    trimmed = String.trim(text)

    if String.match?(trimmed, ~r/^https?:\/\/\S+$/i), do: trimmed, else: nil
  end

  defp url_in(_), do: nil

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="notingen" title="Bağlantı kaydet">
      <p class="mb-4 text-sm opacity-70">
        Adres yapıştırın. Paylaşım hedefi ve yer imi düğmesi Notlar yakalama hattına gider.
      </p>
      <form
        id="link-save-form"
        phx-change="change"
        phx-submit="save"
        class="grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4"
      >
        <label class="form-control">
          <span class="label-text mb-1">URL</span>
          <input
            id="link-url"
            class="input input-bordered w-full"
            type="url"
            name="link[url]"
            value={@url}
            required
          />
        </label>
        <label class="form-control">
          <span class="label-text mb-1">Başlık</span>
          <input
            id="link-title"
            class="input input-bordered w-full"
            type="text"
            name="link[title]"
            value={@title}
          />
        </label>
        <label class="form-control">
          <span class="label-text mb-1">Açıklama</span>
          <textarea
            id="link-description"
            class="textarea textarea-bordered w-full"
            name="link[description]"
            rows="3"
          >{@description}</textarea>
        </label>
        <input
          class="input input-bordered w-full"
          type="text"
          name="link[folder]"
          value={@folder}
          placeholder="Klasör"
        />
        <input
          class="input input-bordered w-full"
          type="text"
          name="link[tags]"
          value={@tags}
          placeholder="etiket1, etiket2"
        />
        <div class="flex flex-wrap gap-2">
          <button id="fetch-title" class="btn" type="button" phx-click="fetch">
            {if @fetching, do: "Okunuyor…", else: "Başlığı getir"}
          </button>
          <button class="btn btn-primary" type="submit">Yer imlerine kaydet</button>
          <.link
            :if={@url != ""}
            id="watch-shared-price"
            navigate={~p"/admin/notingen?#{%{view: "prices", url: @url, title: @title}}"}
            class="btn btn-outline"
          >
            Fiyatını izle
          </.link>
        </div>
      </form>
      <section class="mt-6 rounded-xl border border-base-300 p-4">
        <h2 class="font-semibold">Yer imi düğmesi</h2>
        <p class="mt-1 text-sm opacity-70">Bu adresi tarayıcı yer imi çubuğuna sürükleyin.</p>
        <textarea
          id="bookmarklet"
          class="textarea textarea-bordered mt-3 w-full font-mono text-xs"
          rows="4"
          readonly
        >{@bookmarklet}</textarea>
      </section>
    </.toolkit>
    """
  end
end
