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
       page_title: gettext("Profile"),
       tenant: tenant,
       public_url: Tenants.default_public_url(tenant),
       preview_url: Tenants.default_public_url(tenant)
     )
     |> assign_tenant_form(tenant)}
  end

  def handle_event("validate_domain", %{"tenant" => params}, socket) do
    changeset =
      socket.assigns.tenant
      |> Tenants.Tenant.domain_changeset(params)
      |> Map.put(:action, :validate)

    preview =
      Tenants.preview_public_url(
        params["slug"] || socket.assigns.tenant.slug,
        params["url_mode"] || socket.assigns.tenant.url_mode,
        params["custom_domain"]
      )

    {:noreply,
     socket
     |> assign(form: to_form(changeset, as: :tenant), preview_url: preview)}
  end

  def handle_event("save_domain", %{"tenant" => params}, socket) do
    case Tenants.update_tenant_domains(socket.assigns.tenant, params) do
      {:ok, tenant} ->
        url = Tenants.default_public_url(tenant)

        {:noreply,
         socket
         |> assign(
           tenant: tenant,
           current_tenant: tenant,
           current_scope: %{user: socket.assigns.current_user, tenant: tenant},
           public_url: url,
           preview_url: url
         )
         |> assign_tenant_form(tenant)
         |> put_flash(:info, gettext("Domain settings saved"))}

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
      title={gettext("Profile")}
    >
      <section id="profile-home" class="ntg-list-card">
        <p class="font-semibold">{@current_user.email}</p>
        <p class="mt-2 text-sm opacity-70">
          {gettext(
            "Personal notes and passwords stay private unless you share them. Device-only records never go to the server."
          )}
        </p>
      </section>

      <section id="tenant-domain" class="ntg-list-card mt-4">
        <h2 class="font-semibold text-primary">{gettext("Your NOTINGEN address")}</h2>
        <p class="mt-1 text-sm opacity-70">
          {gettext("Now:")}
          <a
            id="tenant-public-url"
            class="link font-medium"
            href={@public_url}
            target="_blank"
            rel="noopener"
          >
            {@public_url}
          </a>
        </p>

        <.form
          for={@form}
          id="tenant-domain-form"
          phx-change="validate_domain"
          phx-submit="save_domain"
          class="mt-4 space-y-3"
        >
          <.input
            field={@form[:name]}
            type="text"
            label={gettext("Workspace name")}
            autocomplete="organization"
          />
          <.input
            field={@form[:slug]}
            type="text"
            label={gettext("Short name (slug)")}
            placeholder="ornek"
          />

          <fieldset id="tenant-url-mode" class="rounded-xl border border-base-300 p-3">
            <legend class="px-1 text-sm font-medium">{gettext("Address format")}</legend>
            <div class="mt-2 grid gap-2">
              <label class="flex cursor-pointer items-start gap-2 rounded-lg border border-base-300 p-3 has-[:checked]:border-primary">
                <input
                  type="radio"
                  name={@form[:url_mode].name}
                  value="subdomain"
                  checked={@form[:url_mode].value in [nil, "", "subdomain"]}
                  class="radio radio-primary mt-1"
                />
                <span>
                  <span class="font-medium">{gettext("Subdomain")}</span>
                  <span class="block text-xs opacity-60">xxxx.notingen.com</span>
                </span>
              </label>
              <label class="flex cursor-pointer items-start gap-2 rounded-lg border border-base-300 p-3 has-[:checked]:border-primary">
                <input
                  type="radio"
                  name={@form[:url_mode].name}
                  value="path"
                  checked={@form[:url_mode].value == "path"}
                  class="radio radio-primary mt-1"
                />
                <span>
                  <span class="font-medium">{gettext("Path")}</span>
                  <span class="block text-xs opacity-60">notingen.com/xxxx</span>
                </span>
              </label>
              <label class="flex cursor-pointer items-start gap-2 rounded-lg border border-base-300 p-3 has-[:checked]:border-primary">
                <input
                  type="radio"
                  name={@form[:url_mode].name}
                  value="custom"
                  checked={@form[:url_mode].value == "custom"}
                  class="radio radio-primary mt-1"
                />
                <span>
                  <span class="font-medium">{gettext("My own domain")}</span>
                  <span class="block text-xs opacity-60">{gettext("DNS + SSL connect later")}</span>
                </span>
              </label>
            </div>
          </fieldset>

          <.input
            field={@form[:custom_domain]}
            type="text"
            label={gettext("Custom domain")}
            placeholder="notes.example.com"
          />
          <p class="text-xs opacity-60">
            {gettext(
              "If you chose a custom domain, point DNS at this server and enable SSL in NPM. A notingen.com subdomain comes from the slug."
            )}
          </p>

          <p id="tenant-preview" class="rounded-lg bg-base-200 px-3 py-2 text-sm">
            {gettext("Preview:")} <span class="font-medium">{@preview_url}</span>
          </p>

          <button id="tenant-domain-save" type="submit" class="btn btn-primary btn-sm min-h-11">
            {gettext("Save")}
          </button>
        </.form>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
