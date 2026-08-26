defmodule EAnyPanelWeb.DashboardLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.Panel
  alias EAnyPanel.NpmClient

  @tabs [
    dashboard: "Dashboard",
    proxy_hosts: "Proxy Hosts",
    access_lists: "Access Lists",
    certificates: "Certificates",
    users: "Users",
    audit_logs: "Audit Logs",
    settings: "Settings"
  ]

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    socket =
      socket
      |> assign(:current_scope, %{user: user})
      |> assign(:tab, :dashboard)
      |> assign(:tabs, @tabs)
      |> assign(:sidebar_open, false)
      |> assign(:npm_proxy_hosts, NpmClient.list_proxy_hosts())
      |> assign(:npm_access_lists, NpmClient.list_access_lists())
      |> assign(:npm_certificates, NpmClient.list_certificates())
      |> assign(:npm_users, NpmClient.list_users())
      |> assign(:npm_audit_logs, NpmClient.list_audit_logs())
      |> assign(:app_users, Accounts.list_users())
      |> assign(:tools, Panel.list_tools())
      |> assign(:bookmarks, Panel.list_bookmarks())
      |> assign(:secrets, Panel.list_secrets())
      |> assign(:access_logs, Panel.recent_access(nil, 20))

    {:ok, socket}
  end

  def handle_params(%{"tab" => tab}, _uri, socket) do
    tab = String.to_existing_atom(tab)
    {:noreply, assign(socket, :tab, tab)}
  rescue
    _ -> {:noreply, assign(socket, :tab, :dashboard)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  def handle_event("nav", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin?tab=#{tab}")}
  end

  def handle_event("toggle_sidebar", _params, socket) do
    {:noreply, assign(socket, :sidebar_open, not socket.assigns.sidebar_open)}
  end

  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> assign(:npm_proxy_hosts, NpmClient.list_proxy_hosts())
     |> assign(:npm_access_lists, NpmClient.list_access_lists())
     |> assign(:npm_certificates, NpmClient.list_certificates())
     |> assign(:npm_users, NpmClient.list_users())
     |> assign(:npm_audit_logs, NpmClient.list_audit_logs())}
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.DashboardLayouts.app flash={@flash} current_scope={@current_scope}>
      <div class="min-h-screen bg-base-200 flex">
        <!-- Mobile overlay -->
        <%= if @sidebar_open do %>
          <div class="fixed inset-0 bg-black/40 z-40 lg:hidden" phx-click="toggle_sidebar"></div>
        <% end %>
        
    <!-- Sidebar -->
        <aside class={
          "w-64 bg-base-100 min-h-screen p-4 flex flex-col border-r border-base-300 z-50 " <>
            "fixed inset-y-0 left-0 transform transition-transform duration-200 lg:static lg:translate-x-0 " <>
            (if @sidebar_open, do: "translate-x-0", else: "-translate-x-full")
        }>
          <div class="flex items-center justify-between mb-6">
            <div class="flex items-center gap-2">
              <img src={~p"/images/logo.svg"} width="32" alt="e-any" />
              <span class="font-bold text-lg">e-any panel</span>
            </div>
            <button class="btn btn-ghost btn-sm lg:hidden" phx-click="toggle_sidebar">✕</button>
          </div>

          <ul class="menu menu-sm gap-1 flex-1">
            <li><a href={~p"/admin?tab=dashboard"} class={active(@tab, :dashboard)}>Dashboard</a></li>

            <li class="menu-title mt-2">Hosts</li>
            <li>
              <a href={~p"/admin?tab=proxy_hosts"} class={active(@tab, :proxy_hosts)}>
                ↳ Proxy Hosts
              </a>
            </li>
            <li>
              <a href={~p"/admin?tab=access_lists"} class={active(@tab, :access_lists)}>
                ↳ Access Lists
              </a>
            </li>
            <li>
              <a href={~p"/admin?tab=certificates"} class={active(@tab, :certificates)}>
                ↳ Certificates
              </a>
            </li>

            <li class="menu-title mt-2">Yönetim</li>
            <li><a href={~p"/admin?tab=users"} class={active(@tab, :users)}>Users</a></li>
            <li>
              <a href={~p"/admin?tab=audit_logs"} class={active(@tab, :audit_logs)}>Audit Logs</a>
            </li>
            <li><a href={~p"/admin?tab=settings"} class={active(@tab, :settings)}>Settings</a></li>
          </ul>

          <div class="mt-auto pt-4 border-t border-base-300 text-xs opacity-60">
            Signed in as {@current_user.email}
            <.form for={%{}} phx-submit="logout" class="mt-2">
              <button type="submit" class="btn btn-ghost btn-xs">Log out</button>
            </.form>
          </div>
        </aside>
        
    <!-- Content -->
        <main class="flex-1 p-4 sm:p-6 overflow-x-auto">
          <div class="flex justify-between items-center mb-4 gap-2">
            <div class="flex items-center gap-2">
              <button class="btn btn-ghost btn-sm lg:hidden" phx-click="toggle_sidebar">☰</button>
              <h1 class="text-xl sm:text-2xl font-semibold">{@tabs[@tab]}</h1>
            </div>
            <button class="btn btn-sm btn-outline" phx-click="refresh">Yenile</button>
          </div>

          <%= case @tab do %>
            <% :dashboard -> %>
              <div class="grid grid-cols-2 sm:grid-cols-4 gap-4">
                <div class="stat bg-base-100 rounded-box shadow-sm">
                  <div class="stat-title">Proxy Hosts</div>
                  <div class="stat-value text-2xl">{length(@npm_proxy_hosts)}</div>
                </div>
                <div class="stat bg-base-100 rounded-box shadow-sm">
                  <div class="stat-title">Certificates</div>
                  <div class="stat-value text-2xl">{length(@npm_certificates)}</div>
                </div>
                <div class="stat bg-base-100 rounded-box shadow-sm">
                  <div class="stat-title">App Users</div>
                  <div class="stat-value text-2xl">{length(@app_users)}</div>
                </div>
                <div class="stat bg-base-100 rounded-box shadow-sm">
                  <div class="stat-title">Audit Logs</div>
                  <div class="stat-value text-2xl">{length(@npm_audit_logs)}</div>
                </div>
              </div>
            <% :proxy_hosts -> %>
              <!-- Card view (mobile + desktop grid) -->
              <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4 mb-6">
                <%= for h <- @npm_proxy_hosts do %>
                  <div class="card bg-base-100 shadow-sm hover:shadow-md transition-shadow">
                    <div class="card-body p-4">
                      <div class="flex items-start justify-between gap-2">
                        <h3 class="card-title text-base truncate">
                          <a
                            href={"https://#{h.domain}"}
                            class="link link-primary"
                            target="_blank"
                            rel="noopener"
                          >
                            {h.domain}
                          </a>
                        </h3>
                        <span class="badge badge-success badge-sm shrink-0">Online</span>
                      </div>
                      <p class="text-sm opacity-70 truncate">{h.forward_url}</p>
                      <div class="flex flex-wrap gap-2 mt-2">
                        <span class={"badge badge-sm " <> (if h.ssl == "Let's Encrypt", do: "badge-primary", else: "badge-ghost")}>
                          {h.ssl}
                        </span>
                        <span class="badge badge-sm badge-outline">{h.access}</span>
                        <%= if h.block_exploits do %>
                          <span class="badge badge-sm badge-warning">Exploit Guard</span>
                        <% end %>
                      </div>
                      <p class="text-xs opacity-50 mt-2">Created: {h.created_on}</p>
                    </div>
                  </div>
                <% end %>
              </div>
              
    <!-- Table view (desktop) -->
              <div class="overflow-x-auto hidden lg:block">
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>Domain</th>
                      <th>SSL</th>
                      <th>Access</th>
                      <th>Hedef</th>
                      <th>Created</th>
                      <th>Durum</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for h <- @npm_proxy_hosts do %>
                      <tr>
                        <td>
                          <a href={"https://#{h.domain}"} class="link" target="_blank" rel="noopener">
                            {h.domain}
                          </a>
                        </td>
                        <td>{h.ssl}</td>
                        <td>{h.access}</td>
                        <td class="text-sm opacity-70">{h.forward_url}</td>
                        <td class="text-sm opacity-70">{h.created_on}</td>
                        <td><span class="badge badge-success badge-sm">Online</span></td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              </div>
            <% :access_lists -> %>
              <table class="table table-zebra">
                <thead>
                  <tr>
                    <th>ID</th>
                    <th>Name</th>
                    <th>Clients</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for a <- @npm_access_lists do %>
                    <tr>
                      <td>{a.id}</td>
                      <td>{a.name}</td>
                      <td>{a.clients}</td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            <% :certificates -> %>
              <table class="table table-zebra">
                <thead>
                  <tr>
                    <th>ID</th>
                    <th>Domain</th>
                    <th>Expires</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for c <- @npm_certificates do %>
                    <tr>
                      <td>{c.id}</td>
                      <td>{c.domain}</td>
                      <td class="text-sm opacity-70">{c.expires_on}</td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            <% :users -> %>
              <div class="space-y-6">
                <div>
                  <h2 class="text-lg font-semibold mb-2">NPM Users</h2>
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
                      <%= for u <- @npm_users do %>
                        <tr>
                          <td>{u.id}</td>
                          <td>{u.email}</td>
                          <td>{u.name}</td>
                          <td>{if u.disabled, do: "Disabled", else: "Active"}</td>
                        </tr>
                      <% end %>
                    </tbody>
                  </table>
                </div>
                <div>
                  <h2 class="text-lg font-semibold mb-2">Panel Users</h2>
                  <table class="table table-zebra">
                    <thead>
                      <tr>
                        <th>ID</th>
                        <th>Email</th>
                        <th>2FA</th>
                      </tr>
                    </thead>
                    <tbody>
                      <%= for u <- @app_users do %>
                        <tr>
                          <td>{u.id}</td>
                          <td>{u.email}</td>
                          <td>{if u.totp_secret, do: "✓", else: "—"}</td>
                        </tr>
                      <% end %>
                    </tbody>
                  </table>
                </div>
              </div>
            <% :audit_logs -> %>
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
                  <%= for l <- @npm_audit_logs do %>
                    <tr>
                      <td class="text-sm opacity-70">{l.time}</td>
                      <td>{l.object}</td>
                      <td>{l.action}</td>
                      <td class="text-sm opacity-70">{l.actor}</td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            <% :settings -> %>
              <div class="max-w-lg space-y-4">
                <div class="alert alert-info">Panel ayarları buradan yönetilecek (yakında).</div>
                <div class="stat bg-base-100 rounded-box">
                  <div class="stat-title">Tools</div>
                  <div class="stat-value">{length(@tools)}</div>
                </div>
                <div class="stat bg-base-100 rounded-box">
                  <div class="stat-title">Bookmarks</div>
                  <div class="stat-value">{length(@bookmarks)}</div>
                </div>
                <div class="stat bg-base-100 rounded-box">
                  <div class="stat-title">Secrets</div>
                  <div class="stat-value">{length(@secrets)}</div>
                </div>
                <div class="stat bg-base-100 rounded-box">
                  <div class="stat-title">Access Logs</div>
                  <div class="stat-value">{length(@access_logs)}</div>
                </div>
              </div>
          <% end %>
        </main>
      </div>
    </EAnyPanelWeb.DashboardLayouts.app>
    """
  end

  defp active(tab, tab), do: "active"
  defp active(_current, _tab), do: ""
end
