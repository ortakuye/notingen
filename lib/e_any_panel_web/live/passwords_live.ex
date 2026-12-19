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
     |> assign(:page_title, "Şifreler")
     |> assign(:vault_url, vault_url())
     |> assign(:secrets, secrets)
     |> assign(:admin?, user.role == "admin")
     |> assign(:revealed, MapSet.new())
     |> assign(:password_form, password_form())
     |> load_passwords()}
  end

  def handle_event("save_password", %{"password" => attrs}, socket) do
    case PersonalPasswords.create(socket.assigns.current_user.id, attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(password_form: password_form())
         |> put_flash(:info, "Şifre kaydedildi.")
         |> load_passwords()}

      {:error, changeset} ->
        {:noreply, assign(socket, password_form: to_form(changeset, as: :password))}
    end
  end

  def handle_event("reveal_password", %{"id" => id}, socket) do
    case PersonalPasswords.get(socket.assigns.current_user.id, id) do
      nil ->
        {:noreply, socket}

      record ->
        revealed = socket.assigns.revealed

        revealed =
          if MapSet.member?(revealed, record.id) do
            MapSet.delete(revealed, record.id)
          else
            MapSet.put(revealed, record.id)
          end

        {:noreply, assign(socket, revealed: revealed)}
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
     |> put_flash(:info, "Şifre silindi.")
     |> load_passwords()}
  end

  def handle_event("share_password", _params, socket) do
    {:noreply, put_flash(socket, :error, "Şifreler paylaşılamaz.")}
  end

  def handle_event("device_vault_status", _payload, socket), do: {:noreply, socket}
  def handle_event("device_vault_index", _payload, socket), do: {:noreply, socket}

  defp load_passwords(socket) do
    # Always owner-scoped. Never list another user's vault items.
    passwords = PersonalPasswords.list(socket.assigns.current_user.id)
    assign(socket, :passwords, passwords)
  end

  defp password_form do
    to_form(PersonalPassword.changeset(%PersonalPassword{}, %{}), as: :password)
  end

  defp vault_url do
    Application.get_env(:e_any_panel, :vaultwarden_url, "https://vault.notingen.com")
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="passwords" title="Şifreler">
      <p id="passwords-privacy-note" class="mb-4 text-sm opacity-70">
        Şifreler paylaşılamaz, akışa düşmez, sohbete eklenmez. Cihaz kasası sunucuya düz metin göndermez.
      </p>

      <section
        id="device-vault-passwords"
        phx-hook="DeviceVault"
        phx-update="ignore"
        data-kind="password"
        class="mb-6 rounded-xl border border-warning/40 bg-base-100 p-4"
      >
        <p class="font-semibold">🔒 Sadece bu cihazda</p>
        <p class="mt-1 text-xs opacity-70">
          İsterseniz şifreyi yalnızca bu telefon/bilgisayarda tutun. Sunucu içeriği görmez.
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
              placeholder="Cihaz parolası"
              required
              autocomplete="off"
            />
            <button class="btn btn-outline min-h-11" type="submit">Aç</button>
          </form>
        </div>
        <div data-vault-open hidden class="mt-3 grid gap-3">
          <input class="input input-bordered w-full min-h-11" name="local_title" placeholder="Ad" />
          <textarea
            class="textarea textarea-bordered w-full"
            name="local_body"
            rows="3"
            placeholder="kullanıcı / şifre (yalnızca cihazda)"
          ></textarea>
          <div class="flex flex-wrap gap-2">
            <button type="button" class="btn btn-primary btn-sm min-h-11" data-vault-add>
              Cihaza kaydet
            </button>
            <button type="button" class="btn btn-ghost btn-sm min-h-11" data-vault-export>
              Şifreli yedek
            </button>
          </div>
          <div data-vault-list id="device-password-list" class="grid gap-2"></div>
        </div>
      </section>

      <section
        id="saved-passwords"
        class="mb-6 rounded-xl border border-base-300 bg-base-100 p-5"
      >
        <h2 class="text-lg font-semibold">Sunucuda (hesaba özel, paylaşılamaz)</h2>
        <.form
          for={@password_form}
          id="password-page-form"
          phx-submit="save_password"
          class="mt-3 grid gap-3"
        >
          <.input field={@password_form[:title]} label="Ad" required />
          <.input field={@password_form[:username]} label="Kullanıcı adı" />
          <.input field={@password_form[:password]} type="password" label="Şifre" required />
          <.input field={@password_form[:url]} type="url" label="Site" placeholder="https://" />
          <button id="save-page-password" type="submit" class="btn btn-primary w-fit">
            Şifreyi kaydet
          </button>
        </.form>
        <div id="password-page-list" class="mt-4 grid gap-3">
          <p :if={@passwords == []} id="password-page-empty" class="text-sm opacity-60">
            Henüz şifre yok.
          </p>
          <article
            :for={item <- @passwords}
            id={"page-password-#{item.id}"}
            class="rounded-xl border border-base-300 p-4"
          >
            <p class="font-semibold">{item.title}</p>
            <div class="mt-2 grid gap-2 text-sm">
              <div
                :if={item.username not in [nil, ""]}
                id={"page-password-username-row-#{item.id}"}
                class="flex min-w-0 items-center gap-2"
              >
                <span class="w-20 shrink-0 opacity-60">Kullanıcı</span>
                <span class="min-w-0 flex-1 truncate font-mono">{item.username}</span>
                <button
                  id={"page-copy-username-#{item.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs shrink-0"
                  phx-hook="CopyButton"
                  data-copy={item.username}
                  aria-label="Kullanıcı adını kopyala"
                  title="Kopyala"
                >
                  <.icon name="hero-clipboard-document" class="size-4" />
                </button>
              </div>
              <div id={"page-password-secret-row-#{item.id}"} class="flex min-w-0 items-center gap-2">
                <span class="w-20 shrink-0 opacity-60">Şifre</span>
                <span class="min-w-0 flex-1 font-mono">
                  {if MapSet.member?(@revealed, item.id), do: item.password, else: "••••••••"}
                </span>
                <button
                  id={"page-copy-password-#{item.id}"}
                  type="button"
                  class="btn btn-ghost btn-xs shrink-0"
                  phx-click="copy_password"
                  phx-value-id={item.id}
                  aria-label="Şifreyi görüntülemeden kopyala"
                  title="Kopyala"
                >
                  <.icon name="hero-clipboard-document" class="size-4" />
                </button>
              </div>
              <div
                :if={item.url not in [nil, ""]}
                id={"page-password-url-row-#{item.id}"}
                class="flex min-w-0 items-center gap-2"
              >
                <span class="w-20 shrink-0 opacity-60">Link</span>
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
                  aria-label="Linki kopyala"
                  title="Kopyala"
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
                {if MapSet.member?(@revealed, item.id), do: "Gizle", else: "Göster"}
              </button>
              <button
                id={"page-delete-password-#{item.id}"}
                type="button"
                class="btn btn-sm btn-ghost text-error"
                phx-click="delete_password"
                phx-value-id={item.id}
                data-confirm="Bu şifre silinsin mi?"
              >
                Sil
              </button>
            </div>
          </article>
        </div>
      </section>

      <section id="password-choice" class="rounded-xl border border-base-300 bg-base-100 p-5">
        <h2 class="text-lg font-semibold">Vaultwarden</h2>
        <p class="mt-2 text-sm opacity-80">
          Ayrı parola kasası
          <a
            id="vaultwarden-link"
            class="link"
            href={@vault_url}
            target="_blank"
            rel="noopener noreferrer"
          >
            {@vault_url}
          </a>
          adresinde duruyor.
        </p>
        <a class="btn btn-outline mt-4" href={@vault_url} target="_blank" rel="noopener noreferrer">
          Kasayı aç
        </a>
      </section>
      <section class="mt-6">
        <h2 class="mb-2 font-semibold">Paneldeki şifreli kayıtlar</h2>
        <p class="mb-3 text-sm opacity-70">
          Eski secret kayıtları Cloak (AES-256-GCM) ile duruyor. Değerler burada gösterilmez;
          açmak için yönetim panelindeki kilit kullanılır.
        </p>
        <ul id="panel-secrets" class="grid gap-2">
          <li :for={secret <- @secrets} class="rounded-xl border border-base-300 p-3">
            <a class="link" href={~p"/admin?tab=secrets"}>{secret.title}</a>
          </li>
        </ul>
        <p :if={@secrets == []} class="text-sm opacity-60">Görüntülenecek kayıt yok.</p>
      </section>
    </.toolkit>
    """
  end
end
