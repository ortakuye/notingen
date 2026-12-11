defmodule EAnyPanelWeb.PasswordsLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.Panel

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
     |> assign(:page_title, "Parolalar")
     |> assign(:vault_url, vault_url())
     |> assign(:secrets, secrets)}
  end

  defp vault_url do
    Application.get_env(:e_any_panel, :vaultwarden_url, "https://vault.e-any.online")
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="passwords" title="Parolalar">
      <section id="password-choice" class="rounded-xl border border-base-300 bg-base-100 p-5">
        <h2 class="text-lg font-semibold">Vaultwarden</h2>
        <p class="mt-2 text-sm opacity-80">
          Parola kasası panelin içinde yeniden yazılmadı. Kasa
          <a
            id="vaultwarden-link"
            class="link"
            href={@vault_url}
            target="_blank"
            rel="noopener noreferrer"
          >
            {@vault_url}
          </a>
          adresindeki Vaultwarden. Yeni kripto yok; Bitwarden istemcisi bu sunucuya bağlanır.
          Panele parola yapıştırılmaz, MCP oturumu açılmaz.
        </p>
        <a class="btn btn-primary mt-4" href={@vault_url} target="_blank" rel="noopener noreferrer">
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
