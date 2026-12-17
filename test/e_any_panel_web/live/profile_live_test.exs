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

  test "shows domain form and saves custom domain", %{conn: conn, tenant: tenant} do
    {:ok, view, html} = live(conn, ~p"/admin/profile")

    assert html =~ "NOTINGEN domain"
    assert has_element?(view, "#tenant-domain-form")

    view
    |> form("#tenant-domain-form",
      tenant: %{
        name: "E-Any",
        slug: tenant.slug,
        custom_domain: "panel.eany-test.example"
      }
    )
    |> render_submit()

    html = render(view)
    assert html =~ "Domain ayarları kaydedildi"
    assert html =~ "https://panel.eany-test.example"

    updated = Tenants.get_tenant(tenant.id)
    assert updated.custom_domain == "panel.eany-test.example"
    assert updated.name == "E-Any"
  end
end
