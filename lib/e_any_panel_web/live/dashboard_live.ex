defmodule EAnyPanelWeb.DashboardLive do
  @moduledoc """
  Ops hub for NPM hosts, users, and audit — not a second NOTINGEN.

  Personal notes, links, reminders, and passwords live under Ben / Notlar.
  """
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.NpmClient
  alias EAnyPanel.Panel

  @tabs [
    dashboard: "Özet",
    proxy_hosts: "Proxy",
    access_lists: "Access",
    certificates: "Sertifikalar",
    users: "Kullanıcılar",
    activity: "Aktivite",
    audit_logs: "Audit",
    settings: "Ayarlar"
  ]

  @removed_tabs %{
    "landing" => {:patch, "/admin/dashboard"},
    "notes" => {:navigate, "/admin/notingen"},
    "bookmarks" => {:navigate, "/admin/notingen?view=links"},
    "secrets" => {:navigate, "/admin/passwords"},
    "tools" => {:patch, "/admin/dashboard"}
  }

  @default_viewer_tabs [:dashboard]

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    visible_tabs = visible_tabs_for(user)

    socket =
      socket
      |> assign(:current_scope, %{user: user})
      |> assign(:page_title, "Yönetim")
      |> assign(:tab, :dashboard)
      |> assign(:tabs, @tabs)
      |> assign(:visible_tabs, visible_tabs)
      |> assign(:editing_perms_user, nil)
      |> assign(:npm_proxy_hosts, [])
      |> assign(:npm_access_lists, [])
      |> assign(:npm_certificates, [])
      |> assign(:npm_users, [])
      |> assign(:npm_audit_logs, [])
      |> assign(:npm_loaded, false)
      |> assign(:app_users, Accounts.list_users() || [])
      |> assign(:access_logs, Panel.recent_access(nil, 20) || [])
      |> assign(:vault_url, vault_url())

    {:ok, socket}
  end

  def handle_params(%{"tab" => tab}, _uri, socket) when is_map_key(@removed_tabs, tab) do
    case Map.fetch!(@removed_tabs, tab) do
      {:navigate, path} ->
        {:noreply,
         socket
         |> put_flash(:info, "Bu bölüm NOTINGEN içinde.")
         |> push_navigate(to: path)}

      {:patch, path} ->
        {:noreply, push_patch(socket, to: path)}
    end
  end

  def handle_params(%{"tab" => tab}, _uri, socket) do
    tab = String.to_existing_atom(tab)

    if tab in socket.assigns.visible_tabs do
      {:noreply, socket |> assign(:tab, tab) |> maybe_load_npm(tab)}
    else
      {:noreply,
       socket
       |> put_flash(:error, "Bu sekmeye erişim yetkiniz yok.")
       |> push_patch(to: ~p"/admin/dashboard?tab=dashboard")}
    end
  rescue
    _ -> {:noreply, assign(socket, :tab, :dashboard)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, maybe_load_npm(socket, :dashboard)}
  end

  defp maybe_load_npm(socket, tab)
       when tab in [
              :dashboard,
              :proxy_hosts,
              :access_lists,
              :certificates,
              :activity,
              :audit_logs,
              :users
            ] do
    if socket.assigns.npm_loaded do
      socket
    else
      socket
      |> assign(:npm_proxy_hosts, NpmClient.list_proxy_hosts() || [])
      |> assign(:npm_access_lists, NpmClient.list_access_lists() || [])
      |> assign(:npm_certificates, NpmClient.list_certificates() || [])
      |> assign(:npm_users, NpmClient.list_users() || [])
      |> assign(:npm_audit_logs, NpmClient.list_audit_logs() || [])
      |> assign(:npm_loaded, true)
    end
  end

  defp maybe_load_npm(socket, _tab), do: socket

  def handle_event("nav", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)

    if tab_atom in socket.assigns.visible_tabs do
      {:noreply, push_patch(socket, to: ~p"/admin/dashboard?tab=#{tab}")}
    else
      {:noreply, put_flash(socket, :error, "Bu sekmeye erişim yetkiniz yok.")}
    end
  rescue
    _ -> {:noreply, socket}
  end

  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> assign(:npm_proxy_hosts, NpmClient.list_proxy_hosts() || [])
     |> assign(:npm_access_lists, NpmClient.list_access_lists() || [])
     |> assign(:npm_certificates, NpmClient.list_certificates() || [])
     |> assign(:npm_users, NpmClient.list_users() || [])
     |> assign(:npm_audit_logs, NpmClient.list_audit_logs() || [])
     |> assign(:access_logs, Panel.recent_access(nil, 20) || [])
     |> assign(:app_users, Accounts.list_users() || [])
     |> assign(:npm_loaded, true)}
  end

  def handle_event("toggle_user_perms", %{"user_id" => id}, socket) do
    current = socket.assigns[:editing_perms_user]
    new = if current == id, do: nil, else: id
    {:noreply, assign(socket, :editing_perms_user, new)}
  end

  def handle_event("update_user_role", %{"user_id" => id, "role" => role}, socket) do
    if socket.assigns.current_user.role == "admin" do
      with user when not is_nil(user) <- Accounts.get_user(id) do
        allowed =
          case role do
            "admin" -> "[]"
            "manager" -> "[]"
            "viewer" -> Jason.encode!(socket.assigns[:perms_for] || [])
            _ -> "[]"
          end

        Accounts.update_user_roles(user, %{role: role, allowed_tabs: allowed})
      end

      {:noreply, assign(socket, :app_users, Accounts.list_users())}
    else
      {:noreply, put_flash(socket, :error, "Sadece admin rol değiştirebilir.")}
    end
  end

  def handle_event("save_user_perms", %{"user_id" => id, "tabs" => tabs}, socket) do
    if socket.assigns.current_user.role == "admin" do
      with user when not is_nil(user) <- Accounts.get_user(id) do
        Accounts.update_user_roles(user, %{role: user.role, allowed_tabs: Jason.encode!(tabs)})
      end

      {:noreply, assign(socket, :app_users, Accounts.list_users())}
    else
      {:noreply, put_flash(socket, :error, "Sadece admin rol değiştirebilir.")}
    end
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="admin" title="Yönetim">
      <:actions>
        <button
          id="ops-refresh"
          type="button"
          class="btn btn-ghost btn-sm"
          phx-click="refresh"
          title="Yenile"
        >
          <.icon name="hero-arrow-path" class="size-4" />
          <span class="hidden sm:inline">Yenile</span>
        </button>
      </:actions>

      <nav id="ops-tabs" class="mb-5 flex gap-1 overflow-x-auto pb-1" aria-label="Yönetim sekmeleri">
        <.link
          :for={{key, label} <- @tabs}
          :if={key in @visible_tabs}
          id={"ops-tab-#{key}"}
          patch={~p"/admin/dashboard?tab=#{key}"}
          class={[
            "btn btn-sm shrink-0",
            if(@tab == key, do: "btn-primary", else: "btn-ghost")
          ]}
        >
          {label}
        </.link>
      </nav>

      <div id="ops-account" class="mb-4 text-xs opacity-60">
        Giriş yapan: {@current_user.email}
      </div>

      <%= case @tab do %>
        <% :dashboard -> %>
          <section id="ops-home" class="space-y-6">
            <p class="text-sm opacity-70 max-w-xl">
              Sunucu ve erişim işleri burada. Not, bağlantı, anımsatıcı ve şifre Ben / Notlar altında.
            </p>

            <div class="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <.link
                :if={:proxy_hosts in @visible_tabs}
                patch={~p"/admin/dashboard?tab=proxy_hosts"}
                id="ops-stat-proxy"
                class="rounded-xl border border-base-300 bg-base-100 p-4 hover:border-primary/40"
              >
                <p class="text-xs opacity-60">Proxy</p>
                <p class="mt-1 text-2xl font-semibold">{length(@npm_proxy_hosts)}</p>
              </.link>
              <.link
                :if={:certificates in @visible_tabs}
                patch={~p"/admin/dashboard?tab=certificates"}
                id="ops-stat-certs"
                class="rounded-xl border border-base-300 bg-base-100 p-4 hover:border-primary/40"
              >
                <p class="text-xs opacity-60">Sertifikalar</p>
                <p class="mt-1 text-2xl font-semibold">{length(@npm_certificates)}</p>
              </.link>
              <.link
                :if={:users in @visible_tabs}
                patch={~p"/admin/dashboard?tab=users"}
                id="ops-stat-users"
                class="rounded-xl border border-base-300 bg-base-100 p-4 hover:border-primary/40"
              >
                <p class="text-xs opacity-60">Kullanıcılar</p>
                <p class="mt-1 text-2xl font-semibold">{length(@app_users)}</p>
              </.link>
              <.link
                :if={:audit_logs in @visible_tabs}
                patch={~p"/admin/dashboard?tab=audit_logs"}
                id="ops-stat-audit"
                class="rounded-xl border border-base-300 bg-base-100 p-4 hover:border-primary/40"
              >
                <p class="text-xs opacity-60">Audit</p>
                <p class="mt-1 text-2xl font-semibold">{length(@npm_audit_logs)}</p>
              </.link>
            </div>

            <div id="ops-shortcuts" class="grid gap-2 sm:grid-cols-2">
              <.link
                navigate={~p"/admin/notingen"}
                id="ops-go-notingen"
                class="flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-4 py-3 hover:border-primary/40"
              >
                <.icon name="hero-document-text" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">Notlar</span>
                  <span class="text-xs opacity-60">NOTINGEN ana akış</span>
                </span>
              </.link>
              <.link
                navigate={~p"/admin/notingen/sunucular"}
                id="ops-go-sunucular"
                class="flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-4 py-3 hover:border-primary/40"
              >
                <.icon name="hero-server-stack" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">Sunucular</span>
                  <span class="text-xs opacity-60">Kimsufi · Tuxee · servisler</span>
                </span>
              </.link>
              <.link
                navigate={~p"/admin/passwords"}
                id="ops-go-passwords"
                class="flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-4 py-3 hover:border-primary/40"
              >
                <.icon name="hero-key" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">Şifreler</span>
                  <span class="text-xs opacity-60">Kişisel kasa</span>
                </span>
              </.link>
              <a
                id="bitwarden-vault-link"
                href={@vault_url}
                target="_blank"
                rel="noopener noreferrer"
                class="flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-4 py-3 hover:border-primary/40"
              >
                <.icon name="hero-lock-closed" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">Bitwarden kasa</span>
                  <span class="text-xs opacity-60">Vaultwarden</span>
                </span>
              </a>
              <.link
                navigate={~p"/admin/api-tokens"}
                id="ops-go-api"
                class="flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-4 py-3 hover:border-primary/40"
              >
                <.icon name="hero-command-line" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">API anahtarları</span>
                  <span class="text-xs opacity-60">Bearer eany_…</span>
                </span>
              </.link>
              <.link
                navigate={~p"/admin/profile"}
                id="ops-go-profile"
                class="flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-4 py-3 hover:border-primary/40"
              >
                <.icon name="hero-user-circle" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">Profil</span>
                  <span class="text-xs opacity-60">Hesap · 2FA</span>
                </span>
              </.link>
            </div>
          </section>
        <% :proxy_hosts -> %>
          <div id="proxy-hosts-grid" class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
            <article
              :for={h <- @npm_proxy_hosts}
              class={[
                "rounded-xl border border-base-300 bg-base-100 p-4",
                h.ssl == "Let's Encrypt" && "border-t-4 border-t-primary"
              ]}
            >
              <div class="flex items-start justify-between gap-2">
                <a
                  href={"https://#{h.domain}"}
                  class="link link-primary font-medium leading-tight"
                  target="_blank"
                  rel="noopener"
                >
                  {h.domain}
                </a>
                <span class="badge badge-success badge-sm shrink-0">Online</span>
              </div>
              <p class="mt-1 truncate font-mono text-xs opacity-60">{h.forward_url}</p>
              <div class="mt-3 flex flex-wrap gap-1.5">
                <span class={[
                  "badge badge-sm",
                  if(h.ssl == "Let's Encrypt", do: "badge-primary", else: "badge-ghost")
                ]}>
                  {h.ssl}
                </span>
                <span class="badge badge-sm badge-outline">{h.access}</span>
                <span :if={h.block_exploits} class="badge badge-sm badge-warning">Exploit Guard</span>
              </div>
              <p class="mt-3 text-[11px] opacity-40">Created: {h.created_on}</p>
            </article>
            <p :if={@npm_proxy_hosts == []} class="col-span-full py-8 text-center opacity-50">
              Proxy host yok veya NPM yanıt vermedi.
            </p>
          </div>
        <% :access_lists -> %>
          <div class="overflow-x-auto rounded-xl border border-base-300 bg-base-100">
            <table class="table table-zebra">
              <thead>
                <tr>
                  <th>ID</th>
                  <th>Name</th>
                  <th>Clients</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={a <- @npm_access_lists}>
                  <td>{a.id}</td>
                  <td>{a.name}</td>
                  <td>{a.clients}</td>
                </tr>
              </tbody>
            </table>
          </div>
        <% :certificates -> %>
          <div class="overflow-x-auto rounded-xl border border-base-300 bg-base-100">
            <table class="table table-zebra">
              <thead>
                <tr>
                  <th>ID</th>
                  <th>Domain</th>
                  <th>Expires</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={c <- @npm_certificates}>
                  <td>{c.id}</td>
                  <td>{c.domain}</td>
                  <td class="text-sm opacity-70">{c.expires_on}</td>
                </tr>
              </tbody>
            </table>
          </div>
        <% :users -> %>
          <div class="space-y-8">
            <section>
              <h2 class="mb-2 text-lg font-semibold">Panel kullanıcıları</h2>
              <p class="mb-3 text-xs opacity-60">
                admin tüm ops sekmelerini görür · manager / viewer yalnızca atanan sekmeler.
              </p>
              <div class="overflow-x-auto rounded-xl border border-base-300 bg-base-100">
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>ID</th>
                      <th>Email</th>
                      <th>Rol</th>
                      <th>2FA</th>
                      <th>İzinler</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :for={u <- @app_users}>
                      <td>{u.id}</td>
                      <td>{u.email}</td>
                      <td>
                        <.form
                          for={%{}}
                          phx-submit="update_user_role"
                          phx-value-user_id={u.id}
                          class="inline"
                        >
                          <select
                            name="role"
                            class="select select-xs select-bordered"
                            phx-change="update_user_role"
                            phx-value-user_id={u.id}
                          >
                            <option
                              :for={r <- ["viewer", "manager", "admin"]}
                              value={r}
                              selected={u.role == r}
                            >
                              {r}
                            </option>
                          </select>
                        </.form>
                      </td>
                      <td>{if u.totp_secret, do: "✓", else: "—"}</td>
                      <td>
                        <button
                          type="button"
                          class="btn btn-xs btn-outline"
                          phx-click="toggle_user_perms"
                          phx-value-user_id={u.id}
                        >
                          İzinler
                        </button>
                        <div
                          :if={@editing_perms_user == u.id}
                          class="mt-2 rounded bg-base-200 p-2"
                        >
                          <p class="mb-1 text-xs">Sekme bazlı yetki:</p>
                          <.form for={%{}} phx-submit="save_user_perms" phx-value-user_id={u.id}>
                            <div class="flex flex-wrap gap-1">
                              <label
                                :for={t <- Keyword.keys(@tabs)}
                                class="flex items-center gap-1 text-xs"
                              >
                                <input
                                  type="checkbox"
                                  name="tabs[]"
                                  value={t}
                                  checked={Accounts.can_access_tab?(u, to_string(t))}
                                  class="checkbox checkbox-xs"
                                />
                                {t}
                              </label>
                            </div>
                            <button type="submit" class="btn btn-xs btn-primary mt-2">Kaydet</button>
                          </.form>
                        </div>
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>

            <section>
              <h2 class="mb-2 text-lg font-semibold">NPM Users</h2>
              <div class="overflow-x-auto rounded-xl border border-base-300 bg-base-100">
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>ID</th>
                      <th>Email</th>
                      <th>Name</th>
                      <th>Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :for={u <- @npm_users}>
                      <td>{u.id}</td>
                      <td>{u.email}</td>
                      <td>{u.name}</td>
                      <td>{if u.disabled, do: "Disabled", else: "Active"}</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>
          </div>
        <% :activity -> %>
          <div class="grid grid-cols-1 gap-4 lg:grid-cols-2">
            <section class="rounded-xl border border-base-300 bg-base-100 p-4">
              <h2 class="mb-2 font-semibold">Erişim logları</h2>
              <div class="overflow-x-auto">
                <table class="table table-sm table-zebra">
                  <thead>
                    <tr>
                      <th>Zaman</th>
                      <th>Kullanıcı</th>
                      <th>Nesne</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :for={l <- @access_logs}>
                      <td class="text-xs opacity-70">{l.accessed_at}</td>
                      <td class="text-xs">{l.user_id}</td>
                      <td class="text-xs">
                        {(l.secret_id && "secret") || (l.note_id && "note") || "panel"}
                      </td>
                    </tr>
                    <tr :if={@access_logs == []}>
                      <td colspan="3" class="py-4 text-center opacity-50">Kayıt yok</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>
            <section class="rounded-xl border border-base-300 bg-base-100 p-4">
              <h2 class="mb-2 font-semibold">NPM activity</h2>
              <div class="overflow-x-auto">
                <table class="table table-sm table-zebra">
                  <thead>
                    <tr>
                      <th>Zaman</th>
                      <th>Nesne</th>
                      <th>İşlem</th>
                      <th>Actor</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :for={l <- @npm_audit_logs}>
                      <td class="text-xs opacity-70">{l.time}</td>
                      <td class="text-xs">{l.object}</td>
                      <td class="text-xs">{l.action}</td>
                      <td class="text-xs opacity-70">{l.actor}</td>
                    </tr>
                    <tr :if={@npm_audit_logs == []}>
                      <td colspan="4" class="py-4 text-center opacity-50">Kayıt yok</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>
          </div>
        <% :audit_logs -> %>
          <div class="overflow-x-auto rounded-xl border border-base-300 bg-base-100">
            <table class="table table-zebra">
              <thead>
                <tr>
                  <th>Time</th>
                  <th>Object</th>
                  <th>Action</th>
                  <th>Actor</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={l <- @npm_audit_logs}>
                  <td class="text-sm opacity-70">{l.time}</td>
                  <td>{l.object}</td>
                  <td>{l.action}</td>
                  <td class="text-sm opacity-70">{l.actor}</td>
                </tr>
              </tbody>
            </table>
          </div>
        <% :settings -> %>
          <div id="ops-settings" class="max-w-lg space-y-3">
            <p class="text-sm opacity-70">
              Panel ayarları sade tutuluyor. Ortam ve gizli değerler sunucu `.env` / compose üzerinden.
            </p>
            <ul class="space-y-2 text-sm">
              <li>
                <.link navigate={~p"/admin/profile"} class="link">Profil · 2FA</.link>
              </li>
              <li>
                <.link navigate={~p"/admin/api-tokens"} class="link">API anahtarları</.link>
              </li>
              <li>
                <.link navigate={~p"/admin/notingen/sunucular"} class="link">Sunucular</.link>
              </li>
            </ul>
          </div>
      <% end %>
    </.toolkit>
    """
  end

  defp vault_url do
    Application.get_env(:e_any_panel, :vaultwarden_url, "https://vault.e-any.online")
  end

  defp visible_tabs_for(%{role: "admin"}), do: Keyword.keys(@tabs)
  defp visible_tabs_for(%{role: "manager"} = user), do: visible_tabs_from_allowed(user)
  defp visible_tabs_for(%{role: "viewer"} = user), do: visible_tabs_from_allowed(user)
  defp visible_tabs_for(_), do: [:dashboard]

  defp visible_tabs_from_allowed(user) do
    allowed =
      case Accounts.allowed_tabs_for(user) do
        :all ->
          Keyword.keys(@tabs)

        tabs when is_list(tabs) ->
          Enum.filter(Keyword.keys(@tabs), &(Atom.to_string(&1) in tabs))

        _ ->
          []
      end

    (allowed ++ @default_viewer_tabs)
    |> Enum.uniq()
    |> Enum.filter(&(&1 in Keyword.keys(@tabs)))
  end
end
