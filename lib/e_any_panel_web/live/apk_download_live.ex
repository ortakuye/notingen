defmodule EAnyPanelWeb.ApkDownloadLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.MobileReleases

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if user.role != "admin" do
      {:ok,
       socket
       |> put_flash(:error, "Yalnızca yönetici.")
       |> redirect(to: ~p"/admin/dashboard")}
    else
      meta = MobileReleases.android_latest()
      ready? = MobileReleases.android_ready?(meta)

      {:ok,
       assign(socket,
         current_scope: %{user: user},
         page_title: "Android indir",
         meta: meta,
         ready?: ready?,
         size_label: size_label(meta)
       )}
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="notingen"
      title="Android indir"
      show_fab={false}
    >
      <section id="apk-download-page" class="grid gap-4">
        <div class="rounded-2xl border border-base-300 bg-base-100 p-4">
          <p class="text-sm font-semibold text-primary">NOTINGEN Android</p>
          <h2 class="mt-1 text-xl font-bold">{@meta.title} v{@meta.version}</h2>
          <p class="mt-2 text-sm opacity-80">{@meta.notes}</p>

          <dl class="mt-4 grid gap-2 text-sm">
            <div class="flex justify-between gap-2">
              <dt class="opacity-60">Paket</dt>
              <dd class="font-mono text-xs">{@meta.package_id}</dd>
            </div>
            <div class="flex justify-between gap-2">
              <dt class="opacity-60">Dosya</dt>
              <dd>{@meta.filename}</dd>
            </div>
            <div class="flex justify-between gap-2">
              <dt class="opacity-60">Boyut</dt>
              <dd id="apk-size">{@size_label}</dd>
            </div>
            <div class="grid gap-1">
              <dt class="opacity-60">SHA-256</dt>
              <dd id="apk-sha256" class="break-all font-mono text-[11px]">{@meta.sha256}</dd>
            </div>
          </dl>

          <%= if @ready? do %>
            <a
              id="apk-download-btn"
              href={~p"/admin/notingen/apk"}
              class="btn btn-primary mt-5 min-h-12 w-full"
              download={@meta.filename}
            >
              Android uygulamasını indir
            </a>
          <% else %>
            <p id="apk-missing" class="mt-5 rounded-lg bg-warning/15 p-3 text-sm">
              APK dosyası sunucuda henüz yok. Yönetici volume’a yerleştirmeli.
            </p>
          <% end %>
        </div>

        <div id="apk-install-help" class="rounded-2xl border border-base-300 bg-base-100 p-4 text-sm">
          <h3 class="font-semibold">Kurulum (Android Chrome)</h3>
          <ol class="mt-2 list-decimal space-y-2 pl-5 opacity-90">
            <li>Yukarıdaki düğmeyle APK’yı indirin.</li>
            <li>
              Chrome → Ayarlar → Uygulamalar → <strong>bilinmeyen uygulamaları yükle</strong> /
              bu kaynak için izin verin.
            </li>
            <li>İndirilenler’den <code>{@meta.filename}</code> dosyasını açıp kurun.</li>
            <li>NOTINGEN’i açıp panel hesabınızla giriş yapın.</li>
          </ol>
          <p class="mt-3 text-xs opacity-60">
            İndirme giriş gerektirir; herkese açık değildir. İmzalama anahtarları burada yoktur.
          </p>
        </div>

        <.link navigate={~p"/admin/notingen"} class="btn btn-ghost min-h-11">Notlara dön</.link>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp size_label(%{bytes: n}) when is_integer(n) and n > 0 do
    mb = n / 1_000_000
    :erlang.float_to_binary(mb, decimals: 1) <> " MB"
  end

  defp size_label(_), do: "—"
end
