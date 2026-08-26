defmodule EAnyPanelWeb.DashboardLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.Panel

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    socket =
      socket
      |> assign(:current_scope, %{user: user})
      |> assign(:tab, :overview)
      |> assign(:proxy_hosts, EAnyPanel.NpmClient.list_proxy_hosts())
      |> assign(:users, Accounts.list_users())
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
    _ -> {:noreply, assign(socket, :tab, :overview)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  def handle_event("nav", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin?tab=#{tab}")}
  end

  def handle_event("refresh_sites", _params, socket) do
    {:noreply, assign(socket, :proxy_hosts, EAnyPanel.NpmClient.list_proxy_hosts())}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="min-h-screen bg-base-200">
        <div class="navbar bg-base-100 border-b border-base-300 px-4">
          <div class="flex-1">
            <span class="text-lg font-bold">e-any panel</span>
          </div>
          <div class="flex-none flex items-center gap-3">
            <span class="text-sm opacity-70">Signed in as {@current_user.email}</span>
            <.form for={%{}} phx-submit="logout">
              <button type="submit" class="btn btn-ghost btn-sm">Log out</button>
            </.form>
          </div>
        </div>

        <div class="flex">
          <!-- Sidebar -->
          <aside class="w-56 bg-base-100 min-h-[calc(100vh-4rem)] p-4 hidden sm:block">
            <ul class="menu menu-sm gap-1">
              <li>
                <a href={~p"/admin?tab=overview"} class={active(@tab, :overview)}>Genel Bakış</a>
              </li>
              <li><a href={~p"/admin?tab=sites"} class={active(@tab, :sites)}>Siteler</a></li>
              <li><a href={~p"/admin?tab=users"} class={active(@tab, :users)}>Kullanıcılar</a></li>
              <li><a href={~p"/admin?tab=tools"} class={active(@tab, :tools)}>Araçlar</a></li>
              <li>
                <a href={~p"/admin?tab=bookmarks"} class={active(@tab, :bookmarks)}>Yer İşaretleri</a>
              </li>
              <li>
                <a href={~p"/admin?tab=secrets"} class={active(@tab, :secrets)}>Gizli Anahtarlar</a>
              </li>
              <li>
                <a href={~p"/admin?tab=access_logs"} class={active(@tab, :access_logs)}>
                  Erişim Logları
                </a>
              </li>
            </ul>
          </aside>
          
    <!-- Content -->
          <main class="flex-1 p-6">
            <%= case @tab do %>
              <% :overview -> %>
                <div class="grid grid-cols-2 sm:grid-cols-4 gap-4">
                  <div class="stat bg-base-100 rounded-box shadow-sm">
                    <div class="stat-title">Siteler</div>
                    <div class="stat-value text-2xl">{length(@proxy_hosts)}</div>
                  </div>
                  <div class="stat bg-base-100 rounded-box shadow-sm">
                    <div class="stat-title">Kullanıcılar</div>
                    <div class="stat-value text-2xl">{length(@users)}</div>
                  </div>
                  <div class="stat bg-base-100 rounded-box shadow-sm">
                    <div class="stat-title">Araçlar</div>
                    <div class="stat-value text-2xl">{length(@tools)}</div>
                  </div>
                  <div class="stat bg-base-100 rounded-box shadow-sm">
                    <div class="stat-title">Yer İşaretleri</div>
                    <div class="stat-value text-2xl">{length(@bookmarks)}</div>
                  </div>
                </div>
              <% :sites -> %>
                <div class="flex justify-between items-center mb-4">
                  <h2 class="text-xl font-semibold">Siteler (NPM Proxy)</h2>
                  <button class="btn btn-sm btn-outline" phx-click="refresh_sites">Yenile</button>
                </div>
                <div class="overflow-x-auto">
                  <table class="table table-zebra">
                    <thead>
                      <tr>
                        <th>Domain</th>
                        <th>Hedef</th>
                        <th>SSL</th>
                        <th>Durum</th>
                      </tr>
                    </thead>
                    <tbody>
                      <%= for site <- @proxy_hosts do %>
                        <tr>
                          <td>
                            <a
                              href={"https://#{site.domain}"}
                              class="link"
                              target="_blank"
                              rel="noopener"
                            >
                              {site.domain}
                            </a>
                          </td>
                          <td>{site.forward_host}:{site.forward_port}</td>
                          <td>{if site.ssl, do: "✓", else: "—"}</td>
                          <td>{if site.enabled, do: "Aktif", else: "Pasif"}</td>
                        </tr>
                      <% end %>
                    </tbody>
                  </table>
                </div>
              <% :users -> %>
                <h2 class="text-xl font-semibold mb-4">Kullanıcılar</h2>
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>ID</th>
                      <th>E-posta</th>
                      <th>2FA</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for u <- @users do %>
                      <tr>
                        <td>{u.id}</td>
                        <td>{u.email}</td>
                        <td>{if u.totp_secret, do: "✓", else: "—"}</td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              <% :tools -> %>
                <h2 class="text-xl font-semibold mb-4">Araçlar</h2>
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>Ad</th>
                      <th>Kategori</th>
                      <th>Aktif</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for t <- @tools do %>
                      <tr>
                        <td>{t.name}</td>
                        <td>{t.category}</td>
                        <td>{if t.is_active, do: "✓", else: "—"}</td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              <% :bookmarks -> %>
                <h2 class="text-xl font-semibold mb-4">Yer İşaretleri</h2>
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>Başlık</th>
                      <th>URL</th>
                      <th>Kategori</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for b <- @bookmarks do %>
                      <tr>
                        <td>{b.title}</td>
                        <td>
                          <a href={b.url} class="link" target="_blank" rel="noopener">{b.url}</a>
                        </td>
                        <td>{b.category}</td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              <% :secrets -> %>
                <h2 class="text-xl font-semibold mb-4">Gizli Anahtarlar</h2>
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>Başlık</th>
                      <th>Tip</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for s <- @secrets do %>
                      <tr>
                        <td>{s.title}</td>
                        <td>{s.kind}</td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              <% :access_logs -> %>
                <h2 class="text-xl font-semibold mb-4">Erişim Logları</h2>
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>Zaman</th>
                      <th>Kullanıcı</th>
                      <th>Tür</th>
                      <th>Hedef</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for log <- @access_logs do %>
                      <tr>
                        <td>{NaiveDateTime.to_string(log.accessed_at)}</td>
                        <td>{log.user_id}</td>
                        <td>{log.kind}</td>
                        <td>{log.target_id}</td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
            <% end %>
          </main>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp active(tab, tab), do: "active"
  defp active(_current, _tab), do: ""
end
