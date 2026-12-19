defmodule EAnyPanelWeb.Plugs.HostTenantTest do
  use EAnyPanelWeb.ConnCase, async: true

  alias EAnyPanel.Accounts
  alias EAnyPanel.Tenants
  alias EAnyPanelWeb.Plugs.HostTenant

  test "assigns nil tenant on platform host", %{conn: conn} do
    conn =
      conn
      |> Map.put(:host, "notingen.com")
      |> HostTenant.call([])

    assert conn.assigns.current_tenant == nil
  end

  test "assigns tenant for custom domain", %{conn: conn} do
    user =
      Accounts.create_user!(%{
        email: "host-tenant@example.com",
        password: "SuperSecret123!",
        role: "admin"
      })

    tenant = Tenants.ensure_primary_tenant!(user)

    assert {:ok, tenant} =
             Tenants.update_tenant_domains(tenant, %{
               name: "Host Co",
               slug: tenant.slug,
               custom_domain: "panel.hostco.test"
             })

    conn =
      conn
      |> Map.put(:host, "panel.hostco.test")
      |> HostTenant.call([])

    assert conn.assigns.current_tenant.id == tenant.id
  end
end
