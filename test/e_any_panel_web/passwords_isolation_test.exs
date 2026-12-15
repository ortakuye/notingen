defmodule EAnyPanelWeb.PasswordsIsolationTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, PersonalPasswords}

  test "viewer cannot see another user's vault items on /admin/passwords", %{conn: conn} do
    admin =
      Accounts.create_user!(%{
        email: "vault-owner-#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    viewer =
      Accounts.create_user!(%{
        email: "vault-viewer-#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    {:ok, secret} =
      PersonalPasswords.create(admin.id, %{
        "title" => "Ilker-Gizli-Kasa",
        "username" => "owner-only",
        "password" => "super-secret-value",
        "url" => "https://example.invalid"
      })

    assert PersonalPasswords.get(admin.id, secret.id)
    refute PersonalPasswords.get(viewer.id, secret.id)
    assert PersonalPasswords.list(viewer.id) == []

    conn = Plug.Test.init_test_session(conn, %{user_id: viewer.id})
    {:ok, view, html} = live(conn, ~p"/admin/passwords")

    assert has_element?(view, "#saved-passwords")
    assert has_element?(view, "#password-page-empty")
    refute html =~ "Ilker-Gizli-Kasa"
    refute html =~ "super-secret-value"
    refute html =~ "owner-only"
    refute has_element?(view, "#page-password-#{secret.id}")
  end
end
