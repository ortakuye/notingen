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
    :dashboard,
    :proxy_hosts,
    :access_lists,
    :certificates,
    :users,
    :activity,
    :audit_logs,
    :settings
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

    if Accounts.admin?(user) do
      mount_admin(socket, user)
    else
      {:ok,
       socket
       |> put_flash(:error, "Yönetim için yönetici girişi gerekir.")
       |> redirect(to: "/admin/notingen")}
    end
  end

  defp mount_admin(socket, user) do
    visible_tabs = visible_tabs_for(user)

    socket =
      socket
      |> assign(:current_scope, %{user: user})
      |> assign(:page_title, gettext("Admin"))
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
         |> put_flash(:info, gettext("This section lives inside NOTINGEN."))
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
       |> put_flash(:error, gettext("You do not have access to this tab."))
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
      {:noreply, put_flash(socket, :error, gettext("You do not have access to this tab."))}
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
    if Accounts.admin?(socket.assigns.current_user) do
      with user when not is_nil(user) <- Accounts.get_user(id) do
        allowed =
          case role do
            "admin" -> "[]"
            "manager" -> "[]"
            "viewer" -> Jason.encode!(socket.assigns[:perms_for] || [])
            _ -> "[]"
          end

        case Accounts.update_user_roles(user, %{role: role, allowed_tabs: allowed}) do
          {:error, :guest_cannot_be_admin} ->
            {:noreply,
             socket
             |> put_flash(:error, "Misafir üye olmadan yönetici olamaz.")
             |> assign(:app_users, Accounts.list_users())}

          {:error, :guest_cannot_change_role} ->
            {:noreply,
             socket
             |> put_flash(:error, "Misafir üye olmadan rol alamaz.")
             |> assign(:app_users, Accounts.list_users())}

          _ ->
            {:noreply, assign(socket, :app_users, Accounts.list_users())}
        end
      else
        _ -> {:noreply, assign(socket, :app_users, Accounts.list_users())}
      end
    else
      {:noreply, put_flash(socket, :error, gettext("Only an admin can change roles."))}
    end
  end

  def handle_event("save_user_perms", %{"user_id" => id, "tabs" => tabs}, socket) do
    if Accounts.admin?(socket.assigns.current_user) do
      with user when not is_nil(user) <- Accounts.get_user(id) do
        Accounts.update_user_roles(user, %{role: user.role, allowed_tabs: Jason.encode!(tabs)})
      end

      {:noreply, assign(socket, :app_users, Accounts.list_users())}
    else
      {:noreply, put_flash(socket, :error, gettext("Only an admin can change roles."))}
    end
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="admin" title={gettext("Admin")}>
      <:actions>
        <button
          id="ops-refresh"
          type="button"
          class="btn btn-ghost btn-sm"
          phx-click="refresh"
          title={gettext("Refresh")}
        >
          <.icon name="hero-arrow-path" class="size-4" />
          <span class="hidden sm:inline">{gettext("Refresh")}</span>
        </button>
      </:actions>

      <nav
        id="ops-tabs"
        class="mb-5 flex gap-1 overflow-x-auto pb-1"
        aria-label={gettext("Admin tabs")}
      >
        <.link
          :for={key <- @tabs}
          :if={key in @visible_tabs}
          id={"ops-tab-#{key}"}
          patch={~p"/admin/dashboard?tab=#{key}"}
          class={[
            "btn btn-sm shrink-0",
            if(@tab == key, do: "btn-primary", else: "btn-ghost")
          ]}
        >
          {tab_label(key)}
        </.link>
      </nav>

      <div id="ops-account" class="mb-4 text-xs opacity-60">
        {gettext("Signed in:")} {Accounts.display_label(@current_user)}
      </div>

      <%= case @tab do %>
        <% :dashboard -> %>
          <section id="ops-home" class="space-y-6">
            <p class="text-sm opacity-70 max-w-xl">
              {gettext(
                "Server and access work lives here. Notes, links, reminders, and passwords stay under Me / Notes."
              )}
            </p>

            <div class="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <.link
                :if={:proxy_hosts in @visible_tabs}
                patch={~p"/admin/dashboard?tab=proxy_hosts"}
                id="ops-stat-proxy"
                class="ntg-list-card hover:border-primary/40"
              >
                <p class="text-xs opacity-60">{gettext("Proxy")}</p>
                <p class="mt-1 text-2xl font-semibold">{length(@npm_proxy_hosts)}</p>
              </.link>
              <.link
                :if={:certificates in @visible_tabs}
                patch={~p"/admin/dashboard?tab=certificates"}
                id="ops-stat-certs"
                class="ntg-list-card hover:border-primary/40"
              >
                <p class="text-xs opacity-60">{gettext("Certificates")}</p>
                <p class="mt-1 text-2xl font-semibold">{length(@npm_certificates)}</p>
              </.link>
              <.link
                :if={:users in @visible_tabs}
                patch={~p"/admin/dashboard?tab=users"}
                id="ops-stat-users"
                class="ntg-list-card hover:border-primary/40"
              >
                <p class="text-xs opacity-60">{gettext("Users")}</p>
                <p class="mt-1 text-2xl font-semibold">{length(@app_users)}</p>
              </.link>
              <.link
                :if={:audit_logs in @visible_tabs}
                patch={~p"/admin/dashboard?tab=audit_logs"}
                id="ops-stat-audit"
                class="ntg-list-card hover:border-primary/40"
              >
                <p class="text-xs opacity-60">{gettext("Audit")}</p>
                <p class="mt-1 text-2xl font-semibold">{length(@npm_audit_logs)}</p>
              </.link>
            </div>

            <div id="ops-shortcuts" class="grid gap-2 sm:grid-cols-2">
              <.link
                navigate={~p"/admin/notingen"}
                id="ops-go-notingen"
                class="ntg-list-card flex items-center gap-3 hover:border-primary/40"
              >
                <.icon name="hero-document-text" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">{gettext("Notes")}</span>
                  <span class="text-xs opacity-60">{gettext("NOTINGEN main flow")}</span>
                </span>
              </.link>
              <.link
                navigate={~p"/admin/notingen/sunucular"}
                id="ops-go-sunucular"
                class="ntg-list-card flex items-center gap-3 hover:border-primary/40"
              >
                <.icon name="hero-server-stack" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">{gettext("Servers")}</span>
                  <span class="text-xs opacity-60">{gettext("Kimsufi · Tuxee · services")}</span>
                </span>
              </.link>
              <.link
                navigate={~p"/admin/passwords"}
                id="ops-go-passwords"
                class="ntg-list-card flex items-center gap-3 hover:border-primary/40"
              >
                <.icon name="hero-key" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">{gettext("Passwords")}</span>
                  <span class="text-xs opacity-60">{gettext("Personal vault")}</span>
                </span>
              </.link>
              <a
                id="bitwarden-vault-link"
                href={@vault_url}
                target="_blank"
                rel="noopener noreferrer"
                class="ntg-list-card flex items-center gap-3 hover:border-primary/40"
              >
                <.icon name="hero-lock-closed" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">{gettext("Bitwarden vault")}</span>
                  <span class="text-xs opacity-60">Vaultwarden</span>
                </span>
              </a>
              <.link
                navigate={~p"/admin/api-tokens"}
                id="ops-go-api"
                class="ntg-list-card flex items-center gap-3 hover:border-primary/40"
              >
                <.icon name="hero-command-line" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">{gettext("API keys")}</span>
                  <span class="text-xs opacity-60">Bearer eany_…</span>
                </span>
              </.link>
              <.link
                navigate={~p"/admin/profile"}
                id="ops-go-profile"
                class="ntg-list-card flex items-center gap-3 hover:border-primary/40"
              >
                <.icon name="hero-user-circle" class="size-5 shrink-0 opacity-70" />
                <span>
                  <span class="block font-medium">{gettext("Profile")}</span>
                  <span class="text-xs opacity-60">{gettext("Account · 2FA")}</span>
                </span>
              </.link>
            </div>
          </section>
        <% :proxy_hosts -> %>
          <div id="proxy-hosts-grid" class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
            <article
              :for={h <- @npm_proxy_hosts}
              class={[
                "ntg-list-card",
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
                <span class="badge badge-success badge-sm shrink-0">{gettext("Online")}</span>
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
                <span :if={h.block_exploits} class="badge badge-sm badge-warning">
                  {gettext("Exploit Guard")}
                </span>
              </div>
              <p class="mt-3 text-[11px] opacity-40">{gettext("Created:")} {h.created_on}</p>
            </article>
            <p :if={@npm_proxy_hosts == []} class="col-span-full py-8 text-center opacity-50">
              {gettext("No proxy hosts, or NPM did not respond.")}
            </p>
          </div>
        <% :access_lists -> %>
          <div class="ntg-list-card overflow-x-auto">
            <table class="table table-zebra">
              <thead>
                <tr>
                  <th>ID</th>
                  <th>{gettext("Name")}</th>
                  <th>{gettext("Clients")}</th>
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
          <div class="ntg-list-card overflow-x-auto">
            <table class="table table-zebra">
              <thead>
                <tr>
                  <th>ID</th>
                  <th>{gettext("Domain")}</th>
                  <th>{gettext("Expires")}</th>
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
              <h2 class="mb-2 text-lg font-semibold">{gettext("Panel users")}</h2>
              <p class="mb-3 text-xs opacity-60">
                {gettext("admin sees every ops tab · manager / viewer only assigned tabs.")}
              </p>
              <div class="ntg-list-card overflow-x-auto">
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>ID</th>
                      <th>{gettext("Email")}</th>
                      <th>{gettext("Role")}</th>
                      <th>2FA</th>
                      <th>{gettext("Permissions")}</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :for={u <- @app_users}>
                      <td>{u.id}</td>
                      <td>
                        <span id={"ops-user-label-#{u.id}"}>{Accounts.display_label(u)}</span>
                        <span :if={u.guest} class="ml-1 text-xs opacity-60">misafir</span>
                        <span :if={!u.guest} class="block text-xs opacity-50">{u.email}</span>
                      </td>
                      <td>
                        <%= if u.guest do %>
                          <span id={"ops-user-guest-role-#{u.id}"} class="text-xs opacity-70">
                            üye olunca
                          </span>
                        <% else %>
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
                        <% end %>
                      </td>
                      <td>{if u.totp_secret, do: "✓", else: "—"}</td>
                      <td>
                        <button
                          type="button"
                          class="btn btn-xs btn-outline"
                          phx-click="toggle_user_perms"
                          phx-value-user_id={u.id}
                        >
                          {gettext("Permissions")}
                        </button>
                        <div
                          :if={@editing_perms_user == u.id}
                          class="mt-2 rounded bg-base-200 p-2"
                        >
                          <p class="mb-1 text-xs">{gettext("Per-tab access:")}</p>
                          <.form for={%{}} phx-submit="save_user_perms" phx-value-user_id={u.id}>
                            <div class="flex flex-wrap gap-1">
                              <label
                                :for={t <- @tabs}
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
                            <button type="submit" class="btn btn-xs btn-primary mt-2">
                              {gettext("Save")}
                            </button>
                          </.form>
                        </div>
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>

            <section>
              <h2 class="mb-2 text-lg font-semibold">{gettext("NPM users")}</h2>
              <div class="ntg-list-card overflow-x-auto">
                <table class="table table-zebra">
                  <thead>
                    <tr>
                      <th>ID</th>
                      <th>{gettext("Email")}</th>
                      <th>{gettext("Name")}</th>
                      <th>{gettext("Status")}</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :for={u <- @npm_users}>
                      <td>{u.id}</td>
                      <td>{u.email}</td>
                      <td>{u.name}</td>
                      <td>{if u.disabled, do: gettext("Disabled"), else: gettext("Active")}</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>
          </div>
        <% :activity -> %>
          <div class="grid grid-cols-1 gap-4 lg:grid-cols-2">
            <section class="ntg-list-card">
              <h2 class="mb-2 font-semibold">{gettext("Access logs")}</h2>
              <div class="overflow-x-auto">
                <table class="table table-sm table-zebra">
                  <thead>
                    <tr>
                      <th>{gettext("Time")}</th>
                      <th>{gettext("User")}</th>
                      <th>{gettext("Object")}</th>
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
                      <td colspan="3" class="py-4 text-center opacity-50">{gettext("No records")}</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>
            <section class="ntg-list-card">
              <h2 class="mb-2 font-semibold">{gettext("NPM activity")}</h2>
              <div class="overflow-x-auto">
                <table class="table table-sm table-zebra">
                  <thead>
                    <tr>
                      <th>{gettext("Time")}</th>
                      <th>{gettext("Object")}</th>
                      <th>{gettext("Action")}</th>
                      <th>{gettext("Actor")}</th>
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
                      <td colspan="4" class="py-4 text-center opacity-50">{gettext("No records")}</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>
          </div>
        <% :audit_logs -> %>
          <div class="ntg-list-card overflow-x-auto">
            <table class="table table-zebra">
              <thead>
                <tr>
                  <th>{gettext("Time")}</th>
                  <th>{gettext("Object")}</th>
                  <th>{gettext("Action")}</th>
                  <th>{gettext("Actor")}</th>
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
              {gettext(
                "Panel settings stay simple. Environment and secret values come from the server `.env` / compose."
              )}
            </p>
            <ul class="space-y-2 text-sm">
              <li>
                <.link navigate={~p"/admin/profile"} class="link">{gettext("Profile")} · 2FA</.link>
              </li>
              <li>
                <.link navigate={~p"/admin/api-tokens"} class="link">{gettext("API keys")}</.link>
              </li>
              <li>
                <.link navigate={~p"/admin/notingen/sunucular"} class="link">
                  {gettext("Servers")}
                </.link>
              </li>
            </ul>
          </div>
      <% end %>
    </.toolkit>
    """
  end

  defp vault_url do
    Application.get_env(:e_any_panel, :vaultwarden_url, "https://vault.notingen.com")
  end

  defp visible_tabs_for(user) do
    cond do
      Accounts.guest?(user) -> []
      Accounts.admin?(user) -> @tabs
      match?(%{role: "manager"}, user) -> visible_tabs_from_allowed(user)
      match?(%{role: "viewer"}, user) -> visible_tabs_from_allowed(user)
      true -> [:dashboard]
    end
  end

  defp visible_tabs_from_allowed(user) do
    allowed =
      case Accounts.allowed_tabs_for(user) do
        :all ->
          @tabs

        tabs when is_list(tabs) ->
          Enum.filter(@tabs, &(Atom.to_string(&1) in tabs))

        _ ->
          []
      end

    (allowed ++ @default_viewer_tabs)
    |> Enum.uniq()
    |> Enum.filter(&(&1 in @tabs))
  end

  defp tab_label(:dashboard), do: gettext("Overview")
  defp tab_label(:proxy_hosts), do: gettext("Proxy")
  defp tab_label(:access_lists), do: gettext("Access")
  defp tab_label(:certificates), do: gettext("Certificates")
  defp tab_label(:users), do: gettext("Users")
  defp tab_label(:activity), do: gettext("Activity")
  defp tab_label(:audit_logs), do: gettext("Audit")
  defp tab_label(:settings), do: gettext("Settings")
  defp tab_label(_), do: gettext("Admin")
end
