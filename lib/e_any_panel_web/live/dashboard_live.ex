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
    bookmarks: "Bookmarks",
    secrets: "Secrets",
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
      |> assign(:modal, nil)
      |> assign(:editing, nil)
      |> assign(:revealed_secrets, MapSet.new())
      |> assign(:bookmark_form, to_form(%{}))
      |> assign(:secret_form, to_form(%{}))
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

  # --- Modal control ------------------------------------------------------
  def handle_event("open_bookmark_modal", _params, socket) do
    {:noreply,
     assign(socket, modal: :bookmark, editing: nil, bookmark_form: to_form(%Panel.Bookmark{}))}
  end

  def handle_event("open_secret_modal", _params, socket) do
    {:noreply,
     assign(socket, modal: :secret, editing: nil, secret_form: to_form(%Panel.Secret{}))}
  end

  def handle_event("close_modal", _params, socket) do
    {:noreply, assign(socket, :modal, nil)}
  end

  # --- Bookmark CRUD ------------------------------------------------------
  def handle_event("save_bookmark", %{"bookmark" => attrs}, socket) do
    case Panel.create_bookmark(attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(:bookmarks, Panel.list_bookmarks())
         |> assign(:modal, nil)
         |> put_flash(:info, "Bookmark saved")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, bookmark_form: to_form(changeset))}
    end
  end

  def handle_event("delete_bookmark", %{"id" => id}, socket) do
    with bm when not is_nil(bm) <- Panel.get_bookmark(id) do
      Panel.delete_bookmark(bm)
    end

    {:noreply, assign(socket, :bookmarks, Panel.list_bookmarks())}
  end

  # --- Secret CRUD --------------------------------------------------------
  def handle_event("save_secret", %{"secret" => attrs}, socket) do
    case Panel.create_secret(attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(:secrets, Panel.list_secrets())
         |> assign(:modal, nil)
         |> put_flash(:info, "Secret saved")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, secret_form: to_form(changeset))}
    end
  end

  def handle_event("delete_secret", %{"id" => id}, socket) do
    with sec when not is_nil(sec) <- Panel.get_secret(id) do
      Panel.delete_secret(sec)
    end

    {:noreply, assign(socket, :secrets, Panel.list_secrets())}
  end

  def handle_event("toggle_secret", %{"id" => id}, socket) do
    revealed = socket.assigns.revealed_secrets

    revealed =
      if MapSet.member?(revealed, id) do
        MapSet.delete(revealed, id)
      else
        MapSet.put(revealed, id)
      end

    {:noreply, assign(socket, :revealed_secrets, revealed)}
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
            <li><a href={~p"/admin?tab=bookmarks"} class={active(@tab, :bookmarks)}>Bookmarks</a></li>
            <li><a href={~p"/admin?tab=secrets"} class={active(@tab, :secrets)}>Secrets</a></li>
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
                  <div class={"card bg-base-100 shadow-sm hover:shadow-lg hover:-translate-y-0.5 transition-all duration-200 border-t-4 " <> (if h.ssl == "Let's Encrypt", do: "border-primary", else: "border-base-300")}>
                    <div class="card-body p-4">
                      <div class="flex items-start justify-between gap-2">
                        <h3 class="card-title text-base leading-tight">
                          <a
                            href={"https://#{h.domain}"}
                            class="link link-primary hover:link-accent"
                            target="_blank"
                            rel="noopener"
                          >
                            {h.domain}
                          </a>
                        </h3>
                        <span class="badge badge-success gap-1 shrink-0">
                          <span class="w-2 h-2 rounded-full bg-success inline-block"></span>Online
                        </span>
                      </div>
                      <p class="text-xs font-mono opacity-60 truncate mt-1">{h.forward_url}</p>
                      <div class="flex flex-wrap gap-1.5 mt-3">
                        <span class={"badge badge-sm " <> (if h.ssl == "Let's Encrypt", do: "badge-primary", else: "badge-ghost")}>
                          {if h.ssl == "Let's Encrypt", do: "🔒 ", else: "🌐 "}{h.ssl}
                        </span>
                        <span class="badge badge-sm badge-outline">{h.access}</span>
                        <%= if h.block_exploits do %>
                          <span class="badge badge-sm badge-warning">Exploit Guard</span>
                        <% end %>
                      </div>
                      <p class="text-[11px] opacity-40 mt-3">Created: {h.created_on}</p>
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
            <% :bookmarks -> %>
              <div class="flex justify-end mb-4">
                <button class="btn btn-primary btn-sm" phx-click="open_bookmark_modal">
                  + Yeni Bookmark
                </button>
              </div>
              <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
                <%= for bm <- @bookmarks do %>
                  <div class="card bg-base-100 shadow-sm hover:shadow-md transition-shadow">
                    <div class="card-body p-4">
                      <div class="flex items-start justify-between gap-2">
                        <h3 class="card-title text-base truncate">
                          <a href={bm.url} target="_blank" rel="noopener" class="link link-primary">
                            {bm.title}
                          </a>
                        </h3>
                        <button
                          class="btn btn-ghost btn-xs text-error"
                          phx-click="delete_bookmark"
                          phx-value-id={bm.id}
                          phx-confirm="Silinsin mi?"
                        >
                          ✕
                        </button>
                      </div>
                      <p class="text-sm opacity-70 truncate">{bm.url}</p>
                      <%= if bm.category do %>
                        <span class="badge badge-sm badge-outline mt-2 w-fit">{bm.category}</span>
                      <% end %>
                      <%= if bm.note do %>
                        <p class="text-xs opacity-50 mt-2">{bm.note}</p>
                      <% end %>
                    </div>
                  </div>
                <% end %>
                <%= if Enum.empty?(@bookmarks) do %>
                  <div class="col-span-full text-center opacity-50 py-10">
                    Henüz bookmark yok. "+ Yeni Bookmark" ile ekleyin.
                  </div>
                <% end %>
              </div>
            <% :secrets -> %>
              <div class="flex justify-end mb-4">
                <button class="btn btn-primary btn-sm" phx-click="open_secret_modal">
                  + Yeni Secret
                </button>
              </div>
              <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
                <%= for s <- @secrets do %>
                  <div class="card bg-base-100 shadow-sm hover:shadow-md transition-shadow border-l-4 border-warning">
                    <div class="card-body p-4">
                      <div class="flex items-start justify-between gap-2">
                        <div>
                          <h3 class="card-title text-base">{s.title}</h3>
                          <%= if s.url do %>
                            <a
                              href={s.url}
                              target="_blank"
                              rel="noopener"
                              class="text-xs link link-primary"
                            >
                              {s.url}
                            </a>
                          <% end %>
                        </div>
                        <button
                          class="btn btn-ghost btn-xs text-error"
                          phx-click="delete_secret"
                          phx-value-id={s.id}
                          phx-confirm="Silinsin mi?"
                        >
                          ✕
                        </button>
                      </div>
                      <%= if s.username do %>
                        <p class="text-sm mt-1"><span class="opacity-50">User:</span> {s.username}</p>
                      <% end %>
                      <%= if s.password do %>
                        <div class="mt-2">
                          <span class="opacity-50 text-sm">Pass:</span>
                          <div class="flex items-center gap-2 mt-1">
                            <code class="text-sm bg-base-200 px-2 py-1 rounded font-mono break-all">
                              {if MapSet.member?(@revealed_secrets, s.id),
                                do: s.password,
                                else: String.duplicate("•", min(String.length(s.password), 16))}
                            </code>
                            <button
                              class="btn btn-ghost btn-xs"
                              phx-click="toggle_secret"
                              phx-value-id={s.id}
                              title={
                                if MapSet.member?(@revealed_secrets, s.id),
                                  do: "Gizle",
                                  else: "Göster"
                              }
                            >
                              {if MapSet.member?(@revealed_secrets, s.id), do: "🙈", else: "👁"}
                            </button>
                            <button
                              class="btn btn-ghost btn-xs"
                              phx-click={JS.copy(s.password)}
                              title="Kopyala"
                            >
                              📋
                            </button>
                          </div>
                        </div>
                      <% end %>
                      <%= if s.is_critical do %>
                        <span class="badge badge-warning badge-sm mt-2">Kritik</span>
                      <% end %>
                    </div>
                  </div>
                <% end %>
                <%= if Enum.empty?(@secrets) do %>
                  <div class="col-span-full text-center opacity-50 py-10">
                    Henüz secret yok. "+ Yeni Secret" ile ekleyin.
                  </div>
                <% end %>
              </div>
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
          
    <!-- Modals -->
          <%= if @modal == :bookmark do %>
            <dialog class="modal modal-open">
              <div class="modal-box">
                <h3 class="text-lg font-semibold mb-4">Yeni Bookmark</h3>
                <.form for={@bookmark_form} phx-submit="save_bookmark" phx-change="save_bookmark">
                  <.input field={@bookmark_form[:title]} label="Başlık" required />
                  <.input field={@bookmark_form[:url]} label="URL" type="url" required />
                  <.input field={@bookmark_form[:category]} label="Kategori" />
                  <.input field={@bookmark_form[:note]} label="Not" type="textarea" />
                  <div class="modal-action">
                    <button type="button" class="btn" phx-click="close_modal">İptal</button>
                    <button type="submit" class="btn btn-primary">Kaydet</button>
                  </div>
                </.form>
              </div>
              <form method="dialog" class="modal-backdrop">
                <button phx-click="close_modal">close</button>
              </form>
            </dialog>
          <% end %>

          <%= if @modal == :secret do %>
            <dialog class="modal modal-open">
              <div class="modal-box">
                <h3 class="text-lg font-semibold mb-4">Yeni Secret</h3>
                <.form for={@secret_form} phx-submit="save_secret" phx-change="save_secret">
                  <.input field={@secret_form[:title]} label="Başlık" required />
                  <.input field={@secret_form[:username]} label="Kullanıcı Adı" />
                  <.input field={@secret_form[:password]} label="Şifre" type="password" />
                  <.input field={@secret_form[:url]} label="URL" type="url" />
                  <.input field={@secret_form[:notes]} label="Notlar" type="textarea" />
                  <label class="label cursor-pointer justify-start gap-2 mt-2">
                    <.input
                      field={@secret_form[:is_critical]}
                      type="checkbox"
                      class="checkbox checkbox-warning"
                    />
                    <span class="label-text">Kritik (vault re-auth gerekir)</span>
                  </label>
                  <div class="modal-action">
                    <button type="button" class="btn" phx-click="close_modal">İptal</button>
                    <button type="submit" class="btn btn-primary">Kaydet</button>
                  </div>
                </.form>
              </div>
              <form method="dialog" class="modal-backdrop">
                <button phx-click="close_modal">close</button>
              </form>
            </dialog>
          <% end %>
        </main>
      </div>
    </EAnyPanelWeb.DashboardLayouts.app>
    """
  end

  defp active(tab, tab), do: "active"
  defp active(_current, _tab), do: ""
end
