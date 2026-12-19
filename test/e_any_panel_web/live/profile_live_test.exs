defmodule EAnyPanelWeb.ProfileLiveTest do
  use EAnyPanelWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias EAnyPanel.Accounts
  alias EAnyPanel.Tenants

  setup %{conn: conn} do
    user =
      Accounts.create_user!(%{
        email: "profile-domain@example.com",
        password: "SuperSecret123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    %{conn: conn, user: user, tenant: Tenants.primary_for_user(user)}
  end

  test "shows domain form and saves custom domain mode", %{conn: conn, tenant: tenant} do
    {:ok, view, html} = live(conn, ~p"/admin/profile")

    assert html =~ "NOTINGEN adresin"
    assert has_element?(view, "#tenant-domain-form")
    assert has_element?(view, "#tenant-url-mode")

    view
    |> form("#tenant-domain-form",
      tenant: %{
        name: "Acme",
        slug: tenant.slug,
        url_mode: "custom",
        custom_domain: "notes.acme-test.example"
      }
    )
    |> render_submit()

    html = render(view)
    assert html =~ "Domain ayarları kaydedildi"
    assert html =~ "https://notes.acme-test.example"

    updated = Tenants.get_tenant(tenant.id)
    assert updated.custom_domain == "notes.acme-test.example"
    assert updated.url_mode == "custom"
    assert updated.name == "Acme"
  end

  test "saves path mode address", %{conn: conn, tenant: tenant} do
    {:ok, view, _} = live(conn, ~p"/admin/profile")

    view
    |> form("#tenant-domain-form",
      tenant: %{
        name: tenant.name,
        slug: "profilpath",
        url_mode: "path",
        custom_domain: ""
      }
    )
    |> render_submit()

    assert render(view) =~ "https://notingen.com/profilpath"
    assert Tenants.get_tenant(tenant.id).url_mode == "path"
  end
end
