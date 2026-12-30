defmodule EAnyPanelWeb.PasswordsLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.Panel
  alias EAnyPanel.{PersonalPassword, PersonalPasswords}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    secrets =
      if Accounts.can_access_tab?(user, "secrets") do
        Panel.list_secrets()
      else
        []
      end

    {:ok,
     socket
     |> assign(:page_title, gettext("Passwords"))
     |> assign(:vault_url, vault_url())
     |> assign(:secrets, secrets)
     |> assign(:admin?, EAnyPanel.Accounts.admin?(user))
     |> assign(:revealed, MapSet.new())
     |> assign(:revealed_values, %{})
     |> assign(:add_open?, false)
     |> assign(:password_form, password_form())
     |> load_passwords()}
  end

  def handle_event("open_add_password", _params, socket) do
    {:noreply, assign(socket, add_open?: true, password_form: password_form())}
  end

  def handle_event("close_add_password", _params, socket) do
    {:noreply, assign(socket, add_open?: false, password_form: password_form())}
  end

  def handle_event("save_password", %{"password" => attrs}, socket) do
    case PersonalPasswords.create(socket.assigns.current_user.id, attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(password_form: password_form(), add_open?: false)
         |> put_flash(:info, gettext("Password saved."))
         |> load_passwords()}

      {:error, changeset} ->
        {:noreply,
         assign(socket, password_form: to_form(changeset, as: :password), add_open?: true)}
    end
  end

  def handle_event("reveal_password", %{"id" => id}, socket) do
    case PersonalPasswords.get(socket.assigns.current_user.id, id) do
      nil ->
        {:noreply, socket}

      record ->
        revealed = socket.assigns.revealed
        values = socket.assigns.revealed_values

        {revealed, values} =
          if MapSet.member?(revealed, record.id) do
            {MapSet.delete(revealed, record.id), Map.delete(values, record.id)}
          else
            {MapSet.put(revealed, record.id), Map.put(values, record.id, record.password)}
          end

        {:noreply, assign(socket, revealed: revealed, revealed_values: values)}
    end
  end

  def handle_event("copy_password", %{"id" => id}, socket) do
    case PersonalPasswords.get(socket.assigns.current_user.id, id) do
      %{password: password} when is_binary(password) and password != "" ->
        {:noreply, push_event(socket, "clipboard_copy", %{text: password})}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("delete_password", %{"id" => id}, socket) do
    PersonalPasswords.delete(socket.assigns.current_user.id, id)

    {:noreply,
     socket
     |> assign(
       revealed: MapSet.delete(socket.assigns.revealed, parse_id(id)),
       revealed_values: Map.delete(socket.assigns.revealed_values, parse_id(id))
     )
     |> put_flash(:info, gettext("Password deleted."))
     |> load_passwords()}
  end

  def handle_event("share_password", _params, socket) do
    {:noreply, put_flash(socket, :error, gettext("Passwords cannot be shared."))}
  end

  def handle_event("device_vault_status", _payload, socket), do: {:noreply, socket}
  def handle_event("device_vault_index", _payload, socket), do: {:noreply, socket}

  defp load_passwords(socket) do
    # Always owner-scoped. Never list another user's vault items.
    # Strip secret values from list assigns; reveal/copy fetch on demand.
    passwords =
      socket.assigns.current_user.id
      |> PersonalPasswords.list()
      |> Enum.map(&Map.put(&1, :password, nil))

    assign(socket, :passwords, passwords)
  end

  defp password_form do
    to_form(PersonalPassword.changeset(%PersonalPassword{}, %{}), as: :password)
  end

  defp vault_url do
    Application.get_env(:e_any_panel, :vaultwarden_url, "https://vault.notingen.com")
  end

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> int
      _ -> id
    end
  end

  defp secret_text(assigns, id) do
    if MapSet.member?(assigns.revealed, id) do
      Map.get(assigns.revealed_values, id) || "••••••••"
    else
      "••••••••"
    end
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="passwords" title={gettext("Passwords")}>
      <p id="passwords-privacy-note" class="mb-4 text-sm opacity-70">
        {gettext(
          "Passwords cannot be shared, do not appear in the feed, and are never attached to chat. The device vault never sends plaintext to the server."
        )}
      </p>

      <div id="passwords-toolbar" class="mb-4 flex min-w-0 items-center justify-between gap-2">
        <h2 class="text-lg font-semibold">{gettext("Saved passwords")}</h2>
        <button
          id="new-password-btn"
          type="button"
          class="btn btn-primary btn-sm min-h-11 shrink-0"
          phx-click="open_add_password"
        >
          {gettext("+ New password")}
        </button>
      </div>

      <section id="saved-passwords" class="ntg-list-card mb-4">
        <div id="password-page-list" class="grid gap-2">
          <p :if={@passwords == []} id="password-page-empty" class="text-sm opacity-60">
            {gettext("No passwords yet.")}
          </p>
          <article
            :for={item <- @passwords}
            id={"page-password-#{item.id}"}
            class="rounded-xl border border-base-300 bg-base-200/40 p-3"
          >
            <p class="font-semibold">{item.title}</p>
            <div class="mt-2 grid gap-2 text-sm">
              <div
                :if={item.username not in [nil, ""]}
                id={"page-password-username-row-#{item.id}"}
                class="flex min-w-0 items-center gap-2"
              >
                <span class="w-20 shrink-0 opacity-60">{gettext("Username")}</span>
                <span class="min-w-0 flex-1 truncate font-mono">{item.username}</span>
                <button
                  id={"page-copy-username-#{item.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs shrink-0"
                  phx-hook="CopyButton"
                  data-copy={item.username}
                  aria-label={gettext("Copy username")}
                  title={gettext("Copy")}
                >
                  <.icon name="hero-clipboard-document" class="size-4" />
                </button>
              </div>
              <div id={"page-password-secret-row-#{item.id}"} class="flex min-w-0 items-center gap-2">
                <span class="w-20 shrink-0 opacity-60">{gettext("Password")}</span>
                <span class="min-w-0 flex-1 font-mono">{secret_text(assigns, item.id)}</span>
                <button
                  id={"page-copy-password-#{item.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs shrink-0"
                  phx-click="copy_password"
                  phx-value-id={item.id}
                  aria-label={gettext("Copy password without showing it")}
                  title={gettext("Copy")}
                >
                  <.icon name="hero-clipboard-document" class="size-4" />
                </button>
              </div>
              <div
                :if={item.url not in [nil, ""]}
                id={"page-password-url-row-#{item.id}"}
                class="flex min-w-0 items-center gap-2"
              >
                <span class="w-20 shrink-0 opacity-60">{gettext("Link")}</span>
                <a
                  id={"page-password-url-#{item.id}"}
                  class="link min-w-0 flex-1 truncate"
                  href={item.url}
                  target="_blank"
                  rel="noopener noreferrer"
                >
                  {item.url}
                </a>
                <button
                  id={"page-copy-url-#{item.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs shrink-0"
                  phx-hook="CopyButton"
                  data-copy={item.url}
                  aria-label={gettext("Copy link")}
                  title={gettext("Copy")}
                >
                  <.icon name="hero-clipboard-document" class="size-4" />
                </button>
              </div>
            </div>
            <div class="mt-3 flex gap-2">
              <button
                id={"page-reveal-#{item.id}"}
                type="button"
                class="btn btn-sm btn-outline"
                phx-click="reveal_password"
                phx-value-id={item.id}
              >
                {if MapSet.member?(@revealed, item.id),
                  do: gettext("Hide"),
                  else: gettext("Show")}
              </button>
              <button
                id={"page-delete-password-#{item.id}"}
                type="button"
                class="btn btn-sm btn-ghost text-error"
                phx-click="delete_password"
                phx-value-id={item.id}
                data-confirm={gettext("Delete this password?")}
              >
                {gettext("Delete")}
              </button>
            </div>
          </article>
        </div>
      </section>

      <details id="device-vault-fold" class="ntg-fold mb-3">
        <summary id="device-vault-summary">{gettext("This device only")}</summary>
        <section
          id="device-vault-passwords"
          phx-hook="DeviceVault"
          phx-update="ignore"
          data-kind="password"
          class="mt-3 rounded-xl border border-warning/40 bg-base-100 p-4"
        >
          <p class="font-semibold">{gettext("Keep a password only on this phone or computer.")}</p>
          <p class="mt-1 text-xs opacity-70">
            {gettext("The server never sees the contents.")}
          </p>
          <div data-vault-locked class="mt-3">
            <form
              data-vault-unlock
              id="device-password-unlock"
              class="grid gap-2 sm:grid-cols-[1fr_auto]"
            >
              <input
                class="input input-bordered w-full min-h-11"
                type="password"
                name="passphrase"
                placeholder={gettext("Device passphrase")}
                required
                autocomplete="off"
              />
              <button class="btn btn-outline min-h-11" type="submit">{gettext("Unlock")}</button>
            </form>
          </div>
          <div data-vault-open hidden class="mt-3 grid gap-3">
            <input
              class="input input-bordered w-full min-h-11"
              name="local_title"
              placeholder={gettext("Name")}
            />
            <textarea
              class="textarea textarea-bordered w-full"
              name="local_body"
              rows="3"
              placeholder={gettext("username / password (device only)")}
            ></textarea>
            <div class="flex flex-wrap gap-2">
              <button type="button" class="btn btn-primary btn-sm min-h-11" data-vault-add>
                {gettext("Save on device")}
              </button>
              <button type="button" class="btn btn-ghost btn-sm min-h-11" data-vault-export>
                {gettext("Encrypted backup")}
              </button>
            </div>
            <div data-vault-list id="device-password-list" class="grid gap-2"></div>
          </div>
        </section>
      </details>

      <details id="vaultwarden-fold" class="ntg-fold mb-3">
        <summary id="vaultwarden-summary">Vaultwarden</summary>
        <section id="password-choice" class="mt-3 rounded-xl border border-base-300 bg-base-100 p-4">
          <p class="text-sm opacity-80">
            {gettext("A separate password vault lives at")}
            <a
              id="vaultwarden-link"
              class="link"
              href={@vault_url}
              target="_blank"
              rel="noopener noreferrer"
            >
              {@vault_url}
            </a>
          </p>
          <a class="btn btn-outline mt-4" href={@vault_url} target="_blank" rel="noopener noreferrer">
            {gettext("Open vault")}
          </a>
        </section>
      </details>

      <details id="panel-secrets-fold" class="ntg-fold">
        <summary id="panel-secrets-summary">{gettext("Panel encrypted records")}</summary>
        <section class="mt-3">
          <p class="mb-3 text-sm opacity-70">
            {gettext(
              "Older secret records stay under Cloak (AES-256-GCM). Values are not shown here; unlock them from the admin panel."
            )}
          </p>
          <ul id="panel-secrets" class="grid gap-2">
            <li :for={secret <- @secrets} class="rounded-xl border border-base-300 p-3">
              <a class="link" href={~p"/admin?tab=secrets"}>{secret.title}</a>
            </li>
          </ul>
          <p :if={@secrets == []} class="text-sm opacity-60">{gettext("No records to show.")}</p>
        </section>
      </details>

      <div
        :if={@add_open?}
        id="password-add-sheet"
        class="ntg-sheet-backdrop"
        phx-click="close_add_password"
      >
        <div
          class="ntg-sheet"
          id="password-add-panel"
          phx-click-away="close_add_password"
        >
          <div class="mx-auto mb-3 h-1 w-10 rounded-full bg-base-300"></div>
          <div class="mb-3 flex items-center justify-between gap-2">
            <p class="text-sm font-semibold">{gettext("New password")}</p>
            <button
              id="close-add-password"
              type="button"
              class="ntg-icon-btn"
              phx-click="close_add_password"
              aria-label={gettext("Close")}
            >
              <.icon name="hero-x-mark" class="size-4" />
            </button>
          </div>
          <.form
            for={@password_form}
            id="password-page-form"
            action={~p"/admin/passwords"}
            method="post"
            phx-submit="save_password"
            class="grid gap-3"
          >
            <.input field={@password_form[:title]} label={gettext("Name")} required />
            <.input field={@password_form[:username]} label={gettext("Username")} />
            <.input
              field={@password_form[:password]}
              type="password"
              label={gettext("Password")}
              required
            />
            <.input
              field={@password_form[:url]}
              type="url"
              label={gettext("Site")}
              placeholder="https://"
            />
            <button id="save-page-password" type="submit" class="btn btn-primary w-fit min-h-11">
              {gettext("Save password")}
            </button>
          </.form>
        </div>
      </div>
    </.toolkit>
    """
  end
end
