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

  defp load(socket, user) do
    assign(socket,
      current_scope: %{user: user},
      page_title: "Kaynaklar",
      accounts: Sources.list_accounts(user.id),
      waiting: Sources.waiting(user.id),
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
      <section id="sources-home" class="grid gap-4">
        <p id="sources-waiting-count" class="text-sm">
          Bekleyen: {@waiting_count}
        </p>
        <p class="text-sm opacity-70">
          Gelenler gizli not olur. Göster deyince blogda çıkar. Şifre istenmez.
        </p>

        <.form for={@form} id="sources-youtube-form" phx-submit="connect_youtube" class="grid gap-2">
          <.input
            field={@form[:url]}
            label="YouTube kanal bağlantısı"
            placeholder="https://www.youtube.com/@kanal"
          />
          <button id="sources-youtube-connect" type="submit" class="btn btn-primary min-h-11">
            YouTube bağla
          </button>
        </.form>

        <.form for={@form} id="sources-rss-form" phx-submit="connect_rss" class="grid gap-2">
          <.input field={@form[:url]} label="Blog veya RSS adresi" placeholder="https://ornek.com" />
          <button id="sources-rss-connect" type="submit" class="btn btn-outline min-h-11">
            Blog bağla
          </button>
        </.form>

        <.form for={@form} id="sources-link-form" phx-submit="import_link" class="grid gap-2">
          <.input
            field={@form[:url]}
            label="LinkedIn veya başka bir gönderi bağlantısı"
            placeholder="https://"
          />
          <button id="sources-link-import" type="submit" class="btn btn-outline min-h-11">
            Gizli olarak al
          </button>
        </.form>

        <div :if={@instagram?} id="sources-instagram" class="rounded-2xl border border-base-300 p-3">
          <a
            id="sources-instagram-connect"
            class="btn btn-outline min-h-11"
            href={~p"/admin/notingen/kaynaklar/instagram"}
          >
            Instagram bağla
          </a>
        </div>
        <p :if={!@instagram?} id="sources-instagram-off" class="text-xs opacity-60">
          Instagram, uygulama anahtarı yokken kapalı. Gönderi bağlantısını yukarıdan yapıştır.
        </p>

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

        <section id="sources-waiting" class="grid gap-2">
          <h2 class="font-semibold">Bekleyenler</h2>
          <p :if={@waiting == []} id="sources-waiting-empty" class="text-sm opacity-60">
            Bekleyen yok.
          </p>
          <article
            :for={item <- @waiting}
            id={"source-item-#{item.id}"}
            class="rounded-2xl border border-base-300 p-3 grid gap-2"
          >
            <p class="font-medium">{item.hub_entry && item.hub_entry.title}</p>
            <p class="text-xs opacity-60">{item.source_kind}</p>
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
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
