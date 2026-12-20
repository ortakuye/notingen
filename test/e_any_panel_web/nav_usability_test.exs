defmodule EAnyPanelWeb.NavUsabilityTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Messaging}

  defp user!(prefix) do
    Accounts.create_user!(%{
      email: "#{prefix}#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "intuitive chrome: Notes · Inbox · Me", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("nav").id})
    {:ok, view, html} = live(conn, ~p"/admin/notingen")

    assert has_element?(view, "#more-sheet")
    assert has_element?(view, "#more-section-ben", "Me")
    assert has_element?(view, "#more-section-diger", "More")
    refute has_element?(view, "#more-section-cekirdek")
    refute has_element?(view, "#more-section-paylasim")
    refute has_element?(view, "#more-shopping")
    refute has_element?(view, "#more-prices")
    refute has_element?(view, "#more-feed")
    refute has_element?(view, "#more-match")

    for {id, label} <- [
          {"passwords", "Passwords"},
          {"servers", "Servers"},
          {"messages", "Messages"},
          {"approvals", "Approvals"},
          {"work", "Today"},
          {"files", "Files"},
          {"profile", "Profile"},
          {"admin", "Admin"}
        ] do
      assert has_element?(view, "#more-#{id}", label)
    end

    refute has_element?(view, "#more-domains")
    refute has_element?(view, "#desktop-nav-domains")

    assert has_element?(view, "#tab-notingen", "Notes")
    assert has_element?(view, "#tab-inbox", "Inbox")
    assert has_element?(view, "#tab-more-summary", "Me")
    refute has_element?(view, "#tab-reminders")
    refute has_element?(view, "#tab-calendar")
    refute has_element?(view, "#tab-links")
    refute has_element?(view, "#tab-work")
    refute has_element?(view, "#tab-approvals")

    assert has_element?(view, "#desktop-nav-notingen", "Notes")
    assert has_element?(view, "#desktop-nav-inbox", "Inbox")
    assert has_element?(view, "#desktop-nav-passwords", "Passwords")
    refute has_element?(view, "#desktop-nav-reminders")
    refute has_element?(view, "#desktop-nav-links")

    assert has_element?(view, "#header-search")
    assert has_element?(view, "#shell-locale")
    assert has_element?(view, "#desktop-locale")
    assert has_element?(view, "#more-logout", "Log out")
    assert has_element?(view, "#desktop-logout", "Log out")
    assert has_element?(view, "#header-logout")
    assert has_element?(view, "#header-logout-btn", "Log out")
    refute html =~ "Ops panel"

    assert has_element?(view, "#view-all", "Notes")
    assert has_element?(view, "#view-reminders", "Reminders")
    assert has_element?(view, "#view-links", "Links")
    assert has_element?(view, "#view-passwords", "Passwords")
    assert has_element?(view, "#view-domains", "Domains")
    assert has_element?(view, "#view-calendar", "Calendar")

    ids =
      html
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#notes-views [id]")
      |> Enum.map(&LazyHTML.attribute(&1, "id"))
      |> List.flatten()

    assert ids == [
             "view-all",
             "view-reminders",
             "view-links",
             "view-passwords",
             "view-domains",
             "view-calendar"
           ]

    assert has_element?(view, "#notes-templates")
  end

  test "template chips stay on the all notes view", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("chips").id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(view, "#notes-templates")

    {:ok, filtered, _} = live(conn, ~p"/admin/notingen?view=reminders")
    refute has_element?(filtered, "#notes-templates")

    {:ok, links, _} = live(conn, ~p"/admin/notingen?view=links")
    refute has_element?(links, "#notes-templates")

    {:ok, passwords, _} = live(conn, ~p"/admin/notingen?view=passwords")
    refute has_element?(passwords, "#notes-templates")

    {:ok, domains, _} = live(conn, ~p"/admin/notingen?view=domains")
    refute has_element?(domains, "#notes-templates")
  end

  test "unread count sits on Me and Messages; inbox badge on Inbox", %{conn: conn} do
    a = user!("nav-a")
    b = user!("nav-b")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)
    {:ok, _, _} = Messaging.send_message(a.id, conv.id, "selam")

    conn = Plug.Test.init_test_session(conn, %{user_id: b.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen")

    assert has_element?(view, "#tab-more-badge", "1")
    assert has_element?(view, "#tab-inbox-badge", "1")
    assert has_element?(view, "#more-messages-badge", "1")
    assert has_element?(view, "#desktop-messages-badge", "1")
    assert has_element?(view, "#inbox-strip")
  end

  test "gelen page lists unread conversations", %{conn: conn} do
    a = user!("inbox-a")
    b = user!("inbox-b")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)
    {:ok, _, _} = Messaging.send_message(a.id, conv.id, "merhaba gelen")

    conn = Plug.Test.init_test_session(conn, %{user_id: b.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/gelen")

    assert has_element?(view, "#inbox-home")
    assert has_element?(view, "#inbox-messages")
    assert has_element?(view, "#inbox-conv-#{conv.id}")
  end

  test "legacy todos view aliases to reminders", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("alias").id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen?view=todos")
    assert has_element?(view, "#add-due-todo")
    assert has_element?(view, "#view-reminders")
  end

  test "quick switch query finds core pages", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("ara").id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen")

    assert render_hook(view, "quick_switch", %{"q" => "sifre"})
    assert render_hook(view, "quick_switch", %{"q" => "takvim"})
    assert render_hook(view, "quick_switch", %{"q" => "gelen"})
    assert render_hook(view, "quick_switch", %{"q" => "#"})
    assert render_hook(view, "quick_switch", %{"q" => "@"})
    assert render_hook(view, "quick_switch", %{"q" => ""})
  end
end
