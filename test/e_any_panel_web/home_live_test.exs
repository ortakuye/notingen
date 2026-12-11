defmodule EAnyPanelWeb.HomeLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Hub, PersonalPasswords, Repo}

  defp user(role) do
    Accounts.create_user!(%{
      email: "home#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: role
    })
  end

  test "home saves a note and keeps the menu destinations", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    assert has_element?(view, "#desktop-nav-notingen")
    assert has_element?(view, "#desktop-nav-passwords")
    assert has_element?(view, "#desktop-nav-prices")
    assert has_element?(view, "#desktop-nav-alan")
    assert has_element?(view, "#desktop-nav-documents")
    assert has_element?(view, "#desktop-nav-reminders")
    assert has_element?(view, "#nav-prices")
    assert has_element?(view, "#personal-nav")

    view
    |> form("#quick-note-form")
    |> render_submit(%{note: %{title: "", body: "Alışveriş listesi\nsüt"}})

    [note] = Hub.list(admin.id, "note", "", "")
    assert note.title == "Alışveriş listesi"
    assert has_element?(view, "#simple-note-#{note.id}", "Alışveriş listesi")

    view |> element("#view-note-#{note.id}") |> render_click()
    assert has_element?(view, "#simple-note-view")
    view |> element("#close-simple-note") |> render_click()

    view |> element("#edit-note-#{note.id}") |> render_click()

    view
    |> form("#quick-note-form")
    |> render_submit(%{note: %{title: "Market", body: "ekmek"}})

    assert [%{title: "Market", body: "ekmek"}] = Hub.list(admin.id, "note", "", "")
  end

  test "home saves an encrypted password and hides it until reveal", %{conn: conn} do
    admin = user("admin")
    other = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, html} = live(conn, "/admin/notingen")
    refute html =~ "gizli-deger"

    view
    |> form("#quick-password-form")
    |> render_submit(%{
      password: %{
        title: "Posta",
        username: "ilker",
        password: "gizli-deger",
        url: "https://mail.example"
      }
    })

    [saved] = PersonalPasswords.list(admin.id)
    assert saved.title == "Posta"
    html = render(view)
    refute html =~ "gizli-deger"
    assert has_element?(view, "#simple-password-#{saved.id}", "Posta")

    html = view |> element("#reveal-password-#{saved.id}") |> render_click()
    assert html =~ "gizli-deger"

    encrypted =
      Repo.query!("SELECT password FROM personal_passwords WHERE id = $1", [saved.id]).rows
      |> hd()
      |> hd()

    refute encrypted =~ "gizli-deger"
    assert PersonalPasswords.list(other.id) == []
    assert PersonalPasswords.get(other.id, saved.id) == nil

    {:ok, passwords, page} = live(conn, "/admin/passwords")
    assert has_element?(passwords, "#password-page-form")
    assert has_element?(passwords, "#page-password-#{saved.id}")
    refute page =~ "gizli-deger"
  end

  test "menu reaches the earlier workspace", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    {:ok, workspace, _} =
      view |> element("#desktop-nav-alan") |> render_click() |> follow_redirect(conn)

    assert has_element?(workspace, "#new-entry")
    assert has_element?(workspace, "#back-to-notes")
  end

  test "viewer cannot open the simple home", %{conn: conn} do
    viewer = user("viewer")

    assert {:error, {:redirect, %{to: "/admin"}}} =
             live(Plug.Test.init_test_session(conn, %{user_id: viewer.id}), "/admin/notingen")
  end
end
