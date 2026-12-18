defmodule EAnyPanelWeb.RegisterLiveTest do
  use EAnyPanelWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias EAnyPanel.Accounts
  alias EAnyPanel.Tenants

  test "register form creates user with subdomain address", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/register")

    assert html =~ "Kayıt ol"
    assert has_element?(view, "#register-form")
    assert has_element?(view, "#register-url-mode")

    assert {:error, {:live_redirect, %{to: to}}} =
             view
             |> form("#register-form",
               register: %{
                 email: "yeni@ornek.com",
                 password: "SuperSecret123!",
                 name: "Yeni",
                 slug: "yeni",
                 url_mode: "subdomain"
               }
             )
             |> render_submit()

    assert to =~ "/session/create?token="

    user = Accounts.get_user_by_email("yeni@ornek.com")
    assert user
    assert user.role == "viewer"

    tenant = Tenants.primary_for_user(user)
    assert tenant.slug == "yeni"
    assert tenant.url_mode == "subdomain"
    assert Tenants.default_public_url(tenant) == "https://yeni.notingen.com"
  end

  test "register with path mode", %{conn: conn} do
    {:ok, view, _} = live(conn, ~p"/register")

    assert {:error, {:live_redirect, %{to: to}}} =
             view
             |> form("#register-form",
               register: %{
                 email: "yol@ornek.com",
                 password: "SuperSecret123!",
                 name: "Yol",
                 slug: "yolcu",
                 url_mode: "path"
               }
             )
             |> render_submit()

    assert to =~ "/session/create?token="

    tenant = Tenants.primary_for_user(Accounts.get_user_by_email("yol@ornek.com"))
    assert tenant.url_mode == "path"
    assert Tenants.default_public_url(tenant) == "https://notingen.com/yolcu"
  end

  test "login page links to register", %{conn: conn} do
    {:ok, view, _} = live(conn, ~p"/login")
    assert has_element?(view, "#login-to-register")
  end
end
