defmodule EAnyPanel.TenantsTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.Accounts
  alias EAnyPanel.Tenants

  setup do
    user =
      Accounts.create_user!(%{
        email: "tenant-owner@example.com",
        password: "SuperSecret123!",
        role: "admin"
      })

    %{user: user, tenant: Tenants.primary_for_user(user)}
  end

  test "create_user bootstraps a primary tenant", %{user: user, tenant: tenant} do
    assert tenant
    assert tenant.owner_user_id == user.id
    assert tenant.primary
    assert tenant.slug =~ ~r/^[a-z0-9-]+$/
  end

  test "ensure_primary_tenant! is idempotent", %{user: user, tenant: tenant} do
    assert Tenants.ensure_primary_tenant!(user).id == tenant.id
  end

  test "guest tenant slug uses the friendly display name" do
    {:ok, guest} = Accounts.create_guest_user(locale: "en")
    tenant = Tenants.primary_for_user(guest)
    refute tenant.slug =~ "guest-"
    assert tenant.name == guest.display_name
    assert tenant.slug =~ ~r/^[a-z0-9-]+$/
  end

  test "resolve_host matches custom domain", %{tenant: tenant} do
    assert {:ok, updated} =
             Tenants.update_tenant_domains(tenant, %{
               name: tenant.name,
               slug: tenant.slug,
               custom_domain: "panel.koksan.example"
             })

    assert Tenants.resolve_host("panel.koksan.example").id == updated.id
    assert Tenants.resolve_host("https://Panel.Koksan.Example/path").id == updated.id
  end

  test "resolve_host matches notingen subdomain slug", %{tenant: tenant} do
    assert {:ok, updated} =
             Tenants.update_tenant_domains(tenant, %{
               name: "Köksan",
               slug: "koksan",
               custom_domain: nil
             })

    assert Tenants.resolve_host("koksan.notingen.com").id == updated.id
    assert Tenants.resolve_host("notingen.com") == nil
    assert Tenants.resolve_host("panel.e-any.online") == nil
  end

  test "rejects reserved platform custom domains", %{tenant: tenant} do
    assert {:error, changeset} =
             Tenants.update_tenant_domains(tenant, %{
               name: tenant.name,
               slug: tenant.slug,
               custom_domain: "panel.e-any.online"
             })

    assert %{custom_domain: _} = errors_on(changeset)
  end

  test "allowed_origin_host? accepts platform, subdomain, and custom", %{tenant: tenant} do
    assert Tenants.allowed_origin_host?("notingen.com")
    assert Tenants.allowed_origin_host?("localhost")

    assert {:ok, updated} =
             Tenants.update_tenant_domains(tenant, %{
               name: tenant.name,
               slug: "acme",
               url_mode: "custom",
               custom_domain: "notes.acme.test"
             })

    assert Tenants.allowed_origin_host?("acme.notingen.com")
    assert Tenants.allowed_origin_host?(updated.custom_domain)
    refute Tenants.allowed_origin_host?("evil.example")
  end

  test "default_public_url follows url_mode", %{tenant: tenant} do
    assert {:ok, path_tenant} =
             Tenants.update_tenant_domains(tenant, %{
               name: tenant.name,
               slug: "modu",
               url_mode: "path",
               custom_domain: nil
             })

    assert Tenants.default_public_url(path_tenant) == "https://notingen.com/modu"

    assert {:ok, sub} =
             Tenants.update_tenant_domains(path_tenant, %{
               name: tenant.name,
               slug: "modu",
               url_mode: "subdomain",
               custom_domain: nil
             })

    assert Tenants.default_public_url(sub) == "https://modu.notingen.com"
  end

  test "preview_public_url helpers" do
    assert Tenants.preview_public_url("ada", "subdomain") == "https://ada.notingen.com"
    assert Tenants.preview_public_url("ada", "path") == "https://notingen.com/ada"

    assert Tenants.preview_public_url("ada", "custom", "notes.ada.test") ==
             "https://notes.ada.test"
  end
end
