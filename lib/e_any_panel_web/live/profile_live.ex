defmodule EAnyPanelWeb.ProfileLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Tenants

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    tenant = socket.assigns[:current_tenant] || Tenants.ensure_primary_tenant!(user)

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user, tenant: tenant},
       page_title: "Profil",
       tenant: tenant,
       public_url: Tenants.default_public_url(tenant)
     )
     |> assign_tenant_form(tenant)}
  end

  def handle_event("validate_domain", %{"tenant" => params}, socket) do
    changeset =
      socket.assigns.tenant
      |> Tenants.Tenant.domain_changeset(params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, form: to_form(changeset, as: :tenant))}
  end

  def handle_event("save_domain", %{"tenant" => params}, socket) do
    case Tenants.update_tenant_domains(socket.assigns.tenant, params) do
      {:ok, tenant} ->
        {:noreply,
         socket
         |> assign(
           tenant: tenant,
           current_tenant: tenant,
           current_scope: %{user: socket.assigns.current_user, tenant: tenant},
           public_url: Tenants.default_public_url(tenant)
         )
         |> assign_tenant_form(tenant)
         |> put_flash(:info, "Domain ayarları kaydedildi")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :tenant))}
    end
  end

  defp assign_tenant_form(socket, tenant) do
    assign(socket, form: to_form(Tenants.Tenant.domain_changeset(tenant, %{}), as: :tenant))
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="profile"
      title="Profil"
    >
      <section id="profile-home" class="rounded-xl border border-base-300 bg-base-100 p-5">
        <p class="font-semibold">{@current_user.email}</p>
        <p class="mt-2 text-sm opacity-70">
          Kişisel notlar ve şifreler siz paylaşmadıkça gizli kalır. Cihaz-içi kayıtlar sunucuya gitmez.
        </p>
      </section>

      <section id="tenant-domain" class="mt-4 rounded-xl border border-base-300 bg-base-100 p-5">
        <h2 class="font-semibold text-primary">NOTINGEN domain</h2>
        <p class="mt-1 text-sm opacity-70">
          Workspace adı ve isteğe bağlı özel alan adı. Varsayılan adres:
          <span class="font-medium text-base-content">{@public_url}</span>
        </p>

        <.form
          for={@form}
          id="tenant-domain-form"
          phx-change="validate_domain"
          phx-submit="save_domain"
          class="mt-4 space-y-3"
        >
          <.input field={@form[:name]} type="text" label="Workspace adı" autocomplete="organization" />
          <.input
            field={@form[:slug]}
            type="text"
            label="Slug (notingen alt alan)"
            placeholder="ornek"
          />
          <p class="text-xs opacity-60">
            Alt alan biçimi: https://slug.notingen.com — DNS/SSL ayrı bağlanır.
          </p>
          <.input
            field={@form[:custom_domain]}
            type="text"
            label="Özel domain (isteğe bağlı)"
            placeholder="panel.e-any.online"
          />
          <p class="text-xs opacity-60">
            Örnek: panel.e-any.online. DNS’i bu sunucuya yönlendirip NPM’de SSL açın; kayıt sonrası host bu workspace’e bağlanır.
          </p>
          <button id="tenant-domain-save" type="submit" class="btn btn-primary btn-sm">
            Kaydet
          </button>
        </.form>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
