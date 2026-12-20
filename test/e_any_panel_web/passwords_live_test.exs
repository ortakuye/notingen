defmodule EAnyPanelWeb.PasswordsLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, PersonalPasswords}

  defp admin!(conn) do
    user =
      Accounts.create_user!(%{
        email: "pw-ui-#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {Plug.Test.init_test_session(conn, %{user_id: user.id}), user}
  end

  test "username password and url have copy buttons without revealing password", %{conn: conn} do
    {conn, user} = admin!(conn)

    {:ok, item} =
      PersonalPasswords.create(user.id, %{
        "title" => "Tuxee Demo",
        "username" => "ubuntu",
        "password" => "secret-copy-value",
        "url" => "https://tuxee.e-any.online"
      })

    {:ok, view, html} = live(conn, ~p"/admin/passwords")

    assert has_element?(view, "#page-password-#{item.id}")
    assert has_element?(view, "#page-copy-username-#{item.id}[data-copy='ubuntu']")
    assert has_element?(view, "#page-copy-password-#{item.id}[phx-click='copy_password']")
    assert has_element?(view, "#page-copy-url-#{item.id}[data-copy='https://tuxee.e-any.online']")
    assert has_element?(view, "#page-password-url-#{item.id}[href='https://tuxee.e-any.online']")

    # Masked in the page; secret is not embedded in HTML (copied via LiveView event)
    assert html =~ "••••••••"
    refute html =~ "secret-copy-value"
    assert has_element?(view, "#new-password-btn")
    refute has_element?(view, "#password-page-form")
    assert has_element?(view, "#device-vault-fold")
    assert has_element?(view, "#vaultwarden-fold")
    assert has_element?(view, "#panel-secrets-fold")
  end

  test "add password form stays behind the new password button", %{conn: conn} do
    {conn, _user} = admin!(conn)
    {:ok, view, _html} = live(conn, ~p"/admin/passwords")

    refute has_element?(view, "#password-add-sheet")
    view |> element("#new-password-btn") |> render_click()
    assert has_element?(view, "#password-add-sheet")
    assert has_element?(view, "#password-page-form")
    assert has_element?(view, "#save-page-password")
  end
end
