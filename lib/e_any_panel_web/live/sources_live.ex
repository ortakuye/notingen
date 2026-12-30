defmodule EAnyPanelWeb.SourcesLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Sources
  alias EAnyPanel.Sources.Instagram

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    {:ok, load(socket, user)}
  end

  @impl true
  def handle_event("accept", %{"source" => %{"url" => url}}, socket) do
    user = socket.assigns.current_user

    case Sources.accept(user, url) do
      {:ok, _} -> {:noreply, socket |> put_flash(:info, "Gizli olarak geldi.") |> load(user)}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Bu adres alınamadı.")}
    end
  end

  def handle_event("connect_youtube", %{"source" => %{"url" => url}}, socket) do
    user = socket.assigns.current_user

    case Sources.connect_youtube(user, url) do
      {:ok, _} ->
        {:noreply,
         socket |> put_flash(:info, "YouTube bağlandı. Yeni videolar gizli gelir.") |> load(user)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kanal bulunamadı.")}
    end
  end

  def handle_event("connect_rss", %{"source" => %{"url" => url}}, socket) do
    user = socket.assigns.current_user

    case Sources.connect_rss(user, url) do
      {:ok, _} ->
        {:noreply,
         socket |> put_flash(:info, "Blog bağlandı. Yeni yazılar gizli gelir.") |> load(user)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Akış bulunamadı.")}
    end
  end

  def handle_event("import_link", %{"source" => %{"url" => url}}, socket) do
    user = socket.assigns.current_user

    case Sources.import_link(user, url) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Bağlantı gizli olarak geldi.") |> load(user)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Bağlantı alınamadı.")}
    end
  end

  def handle_event("show", %{"id" => id}, socket) do
    user = socket.assigns.current_user

    case Sources.show(user, id) do
      {:ok, _} -> {:noreply, socket |> put_flash(:info, "Blogda görünür.") |> load(user)}
      {:error, :no_blog} -> {:noreply, put_flash(socket, :error, "Önce blog adresini aç.")}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Gösterilemedi.")}
    end
  end

  def handle_event("hide", %{"id" => id}, socket) do
    user = socket.assigns.current_user
    _ = Sources.hide(user, id)
    {:noreply, socket |> put_flash(:info, "Gizlendi.") |> load(user)}
  end

  def handle_event("sync", %{"id" => id}, socket) do
    user = socket.assigns.current_user
    _ = Sources.sync_account(user.id, id)
    {:noreply, load(user_socket(socket, user), user)}
  end

  def handle_event("disconnect", %{"id" => id, "keep" => keep}, socket) do
    user = socket.assigns.current_user
    _ = Sources.disconnect(user, id, keep == "1")
    {:noreply, socket |> put_flash(:info, "Bağlantı kesildi.") |> load(user)}
  end

  defp user_socket(socket, _user), do: socket

  defp source_label("rss"), do: "Akış"
  defp source_label("youtube"), do: "YouTube"
  defp source_label("link"), do: "Bağlantı"
  defp source_label("mastodon"), do: "Mastodon"
  defp source_label("bluesky"), do: "Bluesky"
  defp source_label(other), do: other

  defp load(socket, user) do
    assign(socket,
      current_scope: %{user: user},
      page_title: "Kaynaklar",
      accounts: Sources.list_accounts(user.id),
      waiting: Sources.waiting(user.id),
      shown: Sources.shown(user.id),
      waiting_count: Sources.waiting_count(user.id),
      instagram?: Instagram.configured?(),
      form: to_form(%{"url" => ""}, as: :source)
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="sources"
      title="Kaynaklar"
    >
      <section id="sources-home" class="grid gap-4 pb-28">
        <section id="sources-waiting" class="grid gap-2">
          <h2 class="font-semibold">Bekleyenler · {@waiting_count}</h2>
          <p id="sources-waiting-count" class="sr-only">Bekleyen: {@waiting_count}</p>
          <p :if={@waiting == []} id="sources-waiting-empty" class="text-sm opacity-60">
            Bekleyen yok.
          </p>
          <article
            :for={item <- @waiting}
            id={"source-item-#{item.id}"}
            class="rounded-2xl border border-base-300 p-3 grid gap-2"
          >
            <p class="font-medium">{item.hub_entry && item.hub_entry.title}</p>
            <p class="text-sm opacity-70 line-clamp-3">{item.hub_entry && item.hub_entry.body}</p>
            <p class="text-xs opacity-60">{source_label(item.source_kind)}</p>
            <a
              :if={item.source_url != ""}
              class="link text-xs break-all"
              href={item.source_url}
              target="_blank"
              rel="noopener noreferrer"
            >
              Kaynağı aç
            </a>
            <p :if={item.source_deleted} class="text-xs">Kaynakta artık yok. Not duruyor.</p>
            <button
              id={"source-show-#{item.id}"}
              type="button"
              class="btn btn-primary min-h-11"
              phx-click="show"
              phx-value-id={item.id}
            >
              Göster
            </button>
          </article>
        </section>

        <section :if={@shown != []} id="sources-shown" class="grid gap-2">
          <h2 class="font-semibold">Blogda görünenler</h2>
          <article
            :for={item <- @shown}
            id={"source-shown-#{item.id}"}
            class="rounded-2xl border border-base-300 p-3 grid gap-2"
          >
            <p class="font-medium">{item.hub_entry && item.hub_entry.title}</p>
            <button
              id={"source-hide-#{item.id}"}
              type="button"
              class="btn btn-outline min-h-11"
              phx-click="hide"
              phx-value-id={item.id}
            >
              Gizle
            </button>
          </article>
        </section>

        <p class="text-sm opacity-70">
          Bir adres yapıştır. Kanal, blog veya tek gönderi kendiliğinden anlaşılır. Gelenler gizli kalır.
        </p>

        <.form for={@form} id="sources-accept-form" phx-submit="accept" class="grid gap-2">
          <.input
            field={@form[:url]}
            label="Adres"
            placeholder="YouTube, blog, LinkedIn veya başka bir gönderi"
          />
          <button id="sources-accept" type="submit" class="btn btn-primary min-h-11">Ekle</button>
        </.form>

        <div :if={@instagram?} id="sources-instagram" class="rounded-2xl border border-base-300 p-3">
          <a
            id="sources-instagram-connect"
            class="btn btn-outline min-h-11"
            href={~p"/admin/notingen/kaynaklar/instagram"}
          >
            Instagram hesabını bağla
          </a>
        </div>

        <section id="sources-accounts" class="grid gap-2">
          <article
            :for={account <- @accounts}
            id={"source-account-#{account.id}"}
            class="rounded-2xl border border-base-300 p-3"
          >
            <p class="font-medium">{account.label}</p>
            <p class="text-xs opacity-60">{account.kind}</p>
            <p :if={account.last_error} class="text-xs">
              Son deneme olmadı. Sonra yeniden denenecek.
            </p>
            <div class="mt-2 flex flex-wrap gap-2">
              <button
                id={"source-sync-#{account.id}"}
                type="button"
                class="btn btn-outline btn-sm min-h-11"
                phx-click="sync"
                phx-value-id={account.id}
              >
                Şimdi al
              </button>
              <button
                id={"source-keep-#{account.id}"}
                type="button"
                class="btn btn-ghost btn-sm min-h-11"
                phx-click="disconnect"
                phx-value-id={account.id}
                phx-value-keep="1"
              >
                Kes, notlar kalsın
              </button>
              <button
                id={"source-drop-#{account.id}"}
                type="button"
                class="btn btn-ghost btn-sm min-h-11"
                phx-click="disconnect"
                phx-value-id={account.id}
                phx-value-keep="0"
              >
                Kes ve notları sil
              </button>
            </div>
          </article>
        </section>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
