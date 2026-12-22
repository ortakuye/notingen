defmodule EAnyPanelWeb.SunucularLive do
  @moduledoc """
  Sunucu seç → kaynak tüketimi → ne çalışıyor → nasıl bağlanırım.
  """

  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Infra
  alias EAnyPanel.Infra.Host
  alias EAnyPanel.Notes.MdMirror

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if EAnyPanel.Accounts.personal_workspace?(user) do
      _ = Infra.ensure_defaults!(user.id)

      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "Sunucular",
         host: nil,
         host_domains: [],
         hosts: [],
         groups: [],
         metrics: nil,
         metrics_error: nil,
         ssh_copied?: false
       )
       |> load_hosts()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu alan yalnızca yönetici içindir.")
       |> redirect(to: ~p"/admin/notingen")}
    end
  end

  def handle_params(%{"id" => id}, _uri, socket) do
    host = Infra.get_host!(socket.assigns.current_user.id, id)

    socket =
      socket
      |> assign(
        host: host,
        groups: Infra.services_by_group(host),
        host_domains: EAnyPanel.Domains.domains_for_host(socket.assigns.current_user.id, host.id),
        page_title: host.name,
        ssh_copied?: false
      )
      |> load_metrics(host)

    {:noreply, socket}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply,
     socket
     |> assign(
       host: nil,
       host_domains: [],
       groups: [],
       page_title: "Sunucular",
       metrics: nil,
       metrics_error: nil
     )
     |> load_hosts()}
  end

  def handle_event("refresh_metrics", _, socket) do
    case socket.assigns.host do
      nil -> {:noreply, socket}
      host -> {:noreply, load_metrics(socket, host)}
    end
  end

  def handle_event("new_host", %{"host" => attrs}, socket) do
    case Infra.create_host(socket.assigns.current_user.id, attrs) do
      {:ok, host} ->
        {:noreply,
         socket
         |> put_flash(:info, "Sunucu eklendi.")
         |> push_navigate(to: ~p"/admin/notingen/sunucular/#{host.id}")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Sunucu eklenemedi.")}
    end
  end

  def handle_event("new_service", %{"service" => attrs}, socket) do
    host = socket.assigns.host

    case Infra.create_service(socket.assigns.current_user.id, host.id, attrs) do
      {:ok, _} ->
        host = Infra.get_host!(socket.assigns.current_user.id, host.id)

        {:noreply,
         socket
         |> assign(host: host, groups: Infra.services_by_group(host))
         |> put_flash(:info, "Servis eklendi.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Servis eklenemedi.")}
    end
  end

  def handle_event("save_host_md", _, socket) do
    host = socket.assigns.host

    case MdMirror.save_host_note(socket.assigns.current_user.id, host.id) do
      {:ok, note} ->
        {:noreply,
         socket
         |> put_flash(:info, "Bağlantı notu MD olarak kaydedildi. Şifre yazılmadı.")
         |> push_event(
           "md-mirror:write",
           MdMirror.laptop_payload(socket.assigns.current_user.id, note)
         )}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "MD kopyası yazılamadı.")}
    end
  end

  def handle_event("md_mirror_laptop", %{"ok" => true, "picked" => picked}, socket)
      when picked in [true, "true"] do
    socket = put_flash(socket, :info, "Laptop klasörü seçildi.")

    socket =
      case MdMirror.host_note(socket.assigns.current_user.id, socket.assigns.host.id) do
        %{md_mirror: true} = note ->
          push_event(
            socket,
            "md-mirror:write",
            MdMirror.laptop_payload(socket.assigns.current_user.id, note)
          )

        _ ->
          socket
      end

    {:noreply, socket}
  end

  def handle_event("md_mirror_laptop", %{"ok" => true}, socket) do
    {:noreply, put_flash(socket, :info, "Laptop MD kopyası yazıldı.")}
  end

  def handle_event("md_mirror_laptop", %{"reason" => "folder"}, socket) do
    {:noreply,
     put_flash(
       socket,
       :info,
       "Bağlantı notu MD olarak kaydedildi. Şifre yazılmadı. Laptop için klasör seçin."
     )}
  end

  def handle_event("md_mirror_laptop", _, socket) do
    {:noreply, put_flash(socket, :info, "Laptop klasörü yoksa MD indir kullanın.")}
  end

  def handle_event("save_ssh", %{"host" => attrs}, socket) do
    host = socket.assigns.host

    case Infra.update_host(socket.assigns.current_user.id, host.id, attrs) do
      {:ok, updated} ->
        {:noreply,
         socket
         |> assign(host: updated, groups: Infra.services_by_group(updated))
         |> put_flash(:info, "SSH bilgisi kaydedildi.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kaydedilemedi.")}
    end
  end

  defp load_hosts(socket) do
    assign(socket, hosts: Infra.list_hosts(socket.assigns.current_user.id))
  end

  defp load_metrics(socket, host) do
    case Infra.fetch_metrics(host) do
      {:ok, metrics} ->
        assign(socket, metrics: metrics, metrics_error: nil)

      {:error, reason} ->
        assign(socket, metrics: nil, metrics_error: reason)
    end
  rescue
    error ->
      assign(socket, metrics: nil, metrics_error: Exception.message(error))
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="servers"
      title={@page_title}
      show_fab={false}
      compact_header={not is_nil(@host)}
    >
      <:actions>
        <.link
          :if={@host}
          id="servers-back"
          navigate={~p"/admin/notingen/sunucular"}
          class="ntg-icon-btn"
          aria-label="Liste"
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.link>
      </:actions>

      <%= if @host do %>
        <.host_detail
          host={@host}
          groups={@groups}
          metrics={@metrics}
          metrics_error={@metrics_error}
          ssh_command={Infra.ssh_command(@host)}
          domains={@host_domains}
        />
      <% else %>
        <.host_list hosts={@hosts} />
      <% end %>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  attr :hosts, :list, required: true

  defp host_list(assigns) do
    ~H"""
    <section id="servers-home" class="grid min-w-0 gap-4">
      <p class="text-sm opacity-70">
        Sunucu seç. Kaynaklar, çalışan servisler ve bağlantı yolları alt alta gelir.
      </p>

      <div id="servers-list" class="grid gap-2">
        <.link
          :for={host <- @hosts}
          id={"server-card-#{host.id}"}
          navigate={~p"/admin/notingen/sunucular/#{host.id}"}
          class="ntg-pin-card flex items-center justify-between gap-3 px-4 py-4"
        >
          <div class="min-w-0">
            <p class="truncate text-base font-semibold">{host.name}</p>
            <p class="truncate text-xs opacity-60">
              {host.provider} · {length(host.services)} servis
              <%= if host.hostname do %>
                · {host.hostname}
              <% end %>
            </p>
          </div>
          <.icon name="hero-chevron-right" class="size-5 shrink-0 opacity-50" />
        </.link>
      </div>

      <form
        id="new-host-form"
        phx-submit="new_host"
        class="grid gap-2 rounded-2xl border border-dashed border-base-300 p-4"
      >
        <p class="text-sm font-semibold">Yeni sunucu</p>
        <input
          id="new-host-name"
          name="host[name]"
          class="input input-bordered min-h-11"
          placeholder="Ad (ör. Hetzner)"
          required
        />
        <select id="new-host-provider" name="host[provider]" class="select select-bordered min-h-11">
          <option :for={p <- Host.providers()} value={p}>{p}</option>
        </select>
        <button type="submit" class="btn btn-primary min-h-11">Ekle</button>
      </form>
    </section>
    """
  end

  attr :host, :map, required: true
  attr :groups, :list, required: true
  attr :metrics, :any, default: nil
  attr :metrics_error, :any, default: nil
  attr :ssh_command, :any, default: nil
  attr :domains, :list, default: []

  defp host_detail(assigns) do
    ~H"""
    <section id={"server-detail-#{@host.id}"} class="grid min-w-0 gap-5" phx-hook="MdMirror">
      <header class="min-w-0">
        <p class="text-xs uppercase tracking-wide opacity-50">{@host.provider}</p>
        <h2 class="ntg-page-title is-compact truncate">{@host.name}</h2>
        <p :if={@host.notes} class="mt-1 text-sm opacity-70">{@host.notes}</p>
      </header>

      <section id="server-domains" class="grid gap-1">
        <h3 class="text-sm font-semibold">Bu sunucudaki domainler</h3>
        <.link
          :for={domain <- @domains}
          id={"server-domain-#{domain.id}"}
          navigate={~p"/admin/notingen/n/#{domain.note_id}"}
          class="text-sm underline"
        >
          {domain.name}
        </.link>
        <p :if={@domains == []} class="text-sm opacity-60">Bağlı domain yok.</p>
      </section>

      <%!-- 1. Kaynak tüketimi --%>
      <section id="server-resources" class="grid gap-3">
        <div class="flex items-center justify-between gap-2">
          <h3 class="text-sm font-semibold">Kaynak tüketimi</h3>
          <button
            id="refresh-metrics"
            type="button"
            class="btn btn-ghost btn-xs min-h-9"
            phx-click="refresh_metrics"
          >
            Yenile
          </button>
        </div>

        <div class="grid grid-cols-2 gap-2 sm:grid-cols-4">
          <.link
            :if={@host.metrics_url}
            id="open-netdata"
            href={@host.metrics_url}
            target="_blank"
            rel="noopener noreferrer"
            class="ntg-chip-btn justify-center"
          >
            Netdata
          </.link>
          <.link
            :if={@host.status_url}
            id="open-status"
            href={@host.status_url}
            target="_blank"
            rel="noopener noreferrer"
            class="ntg-chip-btn justify-center"
          >
            Status
          </.link>
          <.link
            :if={@host.portainer_url}
            id="open-portainer"
            href={@host.portainer_url}
            target="_blank"
            rel="noopener noreferrer"
            class="ntg-chip-btn justify-center"
          >
            Portainer
          </.link>
          <.link
            :if={@host.logs_url}
            id="open-logs"
            href={@host.logs_url}
            target="_blank"
            rel="noopener noreferrer"
            class="ntg-chip-btn justify-center"
          >
            Loglar
          </.link>
        </div>

        <%= if @metrics do %>
          <div id="metrics-snapshot" class="grid grid-cols-3 gap-2">
            <div class="rounded-2xl border border-base-300 bg-base-100 px-3 py-3">
              <p class="text-xs opacity-50">RAM used</p>
              <p class="text-lg font-semibold">
                {format_mib(@metrics.ram[:used_mib])}
              </p>
            </div>
            <div class="rounded-2xl border border-base-300 bg-base-100 px-3 py-3">
              <p class="text-xs opacity-50">RAM free</p>
              <p class="text-lg font-semibold">
                {format_mib(@metrics.ram[:free_mib])}
              </p>
            </div>
            <div class="rounded-2xl border border-base-300 bg-base-100 px-3 py-3">
              <p class="text-xs opacity-50">Load 1</p>
              <p class="text-lg font-semibold">
                {@metrics.load[:load1] || "—"}
              </p>
            </div>
          </div>
        <% else %>
          <p id="metrics-fallback" class="text-sm opacity-60">
            Canlı özet alınamadı
            <%= if @metrics_error do %>
              ({inspect(@metrics_error)}).
            <% end %>
            Üstteki Netdata / Status / Portainer ile bak.
          </p>
        <% end %>
      </section>

      <%!-- 2. SSH / host bağlantısı --%>
      <section id="server-connect-host" class="grid gap-2 rounded-2xl border border-base-300 p-4">
        <h3 class="text-sm font-semibold">Sunucuya bağlan (SSH)</h3>
        <form id="ssh-form" phx-submit="save_ssh" class="grid gap-2 sm:grid-cols-3">
          <input
            id="ssh-host"
            name="host[ssh_host]"
            value={@host.ssh_host}
            class="input input-bordered min-h-11"
            placeholder="IP veya host"
          />
          <input
            id="ssh-user"
            name="host[ssh_user]"
            value={@host.ssh_user}
            class="input input-bordered min-h-11"
            placeholder="kullanıcı"
          />
          <input
            id="ssh-port"
            name="host[ssh_port]"
            type="number"
            value={@host.ssh_port || 22}
            class="input input-bordered min-h-11"
            placeholder="port"
          />
          <button type="submit" class="btn btn-outline min-h-11 sm:col-span-3">SSH kaydet</button>
        </form>
        <div
          :if={@ssh_command}
          id="ssh-command-box"
          class="flex flex-wrap items-center gap-2 rounded-xl bg-base-200 px-3 py-2 font-mono text-xs"
        >
          <code id="ssh-command-text" class="min-w-0 flex-1 break-all">{@ssh_command}</code>
          <button
            id="copy-ssh"
            type="button"
            class="btn btn-ghost btn-xs"
            phx-hook="CopyButton"
            data-copy={@ssh_command}
          >
            Kopyala
          </button>
        </div>
        <p class="text-xs opacity-60">
          Anahtar/şifre burada tutulmaz — Şifreler veya <a
            class="link"
            href="https://vault.notingen.com"
            target="_blank"
            rel="noopener"
          >Vaultwarden</a>.
        </p>
        <div class="flex flex-wrap gap-2">
          <button
            id="server-md-mirror"
            type="button"
            class="btn btn-outline btn-sm min-h-11"
            phx-click="save_host_md"
          >
            Bağlantıyı MD kaydet
          </button>
          <button
            id="server-md-pick-folder"
            type="button"
            class="btn btn-ghost btn-sm min-h-11"
            data-md-pick-folder
          >
            Laptop klasörü seç
          </button>
        </div>
      </section>

      <%!-- 3. Ne çalışıyor --%>
      <section id="server-services" class="grid gap-4">
        <h3 class="text-sm font-semibold">Ne çalışıyor</h3>

        <div
          :for={{group, services} <- @groups}
          id={"service-group-#{slug(group)}"}
          class="grid gap-2"
        >
          <p class="text-xs font-semibold uppercase tracking-wide opacity-50">{group}</p>
          <article
            :for={svc <- services}
            id={"service-#{svc.id}"}
            class="ntg-pin-card grid gap-2 px-4 py-3"
          >
            <div class="flex min-w-0 items-start justify-between gap-2">
              <div class="min-w-0">
                <p class="truncate font-semibold">{svc.name}</p>
                <p class="truncate text-xs opacity-60">
                  {svc.kind}{if svc.container_name, do: " · #{svc.container_name}", else: ""}
                </p>
              </div>
              <span class="badge badge-ghost badge-sm shrink-0">{svc.role || svc.kind}</span>
            </div>

            <p :if={svc.connect_hint} class="text-sm opacity-80">{svc.connect_hint}</p>
            <p :if={svc.stack_path} class="font-mono text-xs opacity-50">{svc.stack_path}</p>
            <p :if={svc.ports} class="text-xs opacity-60">Portlar: {svc.ports}</p>

            <div class="flex flex-wrap gap-2 pt-1">
              <.link
                :if={svc.url}
                id={"service-open-#{svc.id}"}
                href={svc.url}
                target="_blank"
                rel="noopener noreferrer"
                class="btn btn-primary btn-sm min-h-10"
              >
                Aç / bağlan
              </.link>
              <.link
                :if={@host.logs_url && svc.container_name}
                id={"service-logs-#{svc.id}"}
                href={@host.logs_url}
                target="_blank"
                rel="noopener noreferrer"
                class="btn btn-outline btn-sm min-h-10"
              >
                Log
              </.link>
              <.link
                :if={@host.portainer_url}
                id={"service-portainer-#{svc.id}"}
                href={@host.portainer_url}
                target="_blank"
                rel="noopener noreferrer"
                class="btn btn-ghost btn-sm min-h-10"
              >
                Portainer
              </.link>
              <.link
                :if={svc.personal_password_id}
                id={"service-password-#{svc.id}"}
                navigate={~p"/admin/passwords"}
                class="btn btn-ghost btn-sm min-h-10"
              >
                Şifre
              </.link>
            </div>
          </article>
        </div>

        <form
          id="new-service-form"
          phx-submit="new_service"
          class="grid gap-2 rounded-2xl border border-dashed border-base-300 p-4"
        >
          <p class="text-sm font-semibold">Servis ekle</p>
          <input
            id="new-service-name"
            name="service[name]"
            class="input input-bordered min-h-11"
            placeholder="Ad"
            required
          />
          <input
            id="new-service-url"
            name="service[url]"
            class="input input-bordered min-h-11"
            placeholder="https://…"
          />
          <input
            id="new-service-hint"
            name="service[connect_hint]"
            class="input input-bordered min-h-11"
            placeholder="Nasıl bağlanılır?"
          />
          <input type="hidden" name="service[kind]" value="app" />
          <input type="hidden" name="service[group_name]" value="Diğer" />
          <button type="submit" class="btn btn-outline min-h-11">Ekle</button>
        </form>
      </section>
    </section>
    """
  end

  defp format_mib(nil), do: "—"
  defp format_mib(n) when is_number(n) and n >= 1024, do: "#{Float.round(n / 1024, 1)} Gi"
  defp format_mib(n) when is_number(n), do: "#{n} Mi"
  defp format_mib(_), do: "—"

  defp slug("İzleme"), do: "izleme"
  defp slug("NOTINGEN"), do: "notingen"
  defp slug("Çekirdek"), do: "cekirdek"
  defp slug("Agent / AI"), do: "agent-ai"
  defp slug("Trading"), do: "trading"
  defp slug("Diğer"), do: "diger"

  defp slug(group) when is_binary(group) do
    group
    |> String.downcase(:ascii)
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  defp slug(_), do: "other"
end
