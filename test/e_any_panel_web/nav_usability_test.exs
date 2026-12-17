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

  test "core note-variant tabs and slim Daha menu", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("nav").id})
    {:ok, view, html} = live(conn, ~p"/admin/notingen")

    assert has_element?(view, "#more-sheet")
    assert has_element?(view, "#more-section-cekirdek", "Çekirdek")
    assert has_element?(view, "#more-section-diger", "Diğer")
    refute has_element?(view, "#more-section-paylasim")
    refute has_element?(view, "#more-shopping")
    refute has_element?(view, "#more-prices")
    refute has_element?(view, "#more-feed")
    refute has_element?(view, "#more-match")

    for {id, label} <- [
          {"passwords", "Şifreler"},
          {"messages", "Mesajlar"},
          {"approvals", "Onaylar"},
          {"work", "Bugün"},
          {"files", "Dosyalar"},
          {"profile", "Profil"},
          {"admin", "Yönetim paneli"}
        ] do
      assert has_element?(view, "#more-#{id}", label)
    end

    assert has_element?(view, "#tab-notingen", "Notlar")
    assert has_element?(view, "#tab-reminders", "Anımsatıcı")
    assert has_element?(view, "#tab-calendar", "Takvim")
    assert has_element?(view, "#tab-links", "Bağlantı")
    refute has_element?(view, "#tab-work")
    refute has_element?(view, "#tab-approvals")

    assert has_element?(view, "#desktop-nav-notingen", "Notlar")
    assert has_element?(view, "#desktop-nav-reminders", "Anımsatıcılar")
    assert has_element?(view, "#desktop-nav-calendar", "Takvim")
    assert has_element?(view, "#desktop-nav-links", "Bağlantılar")
    assert has_element?(view, "#desktop-nav-passwords", "Şifreler")

    assert has_element?(view, "#header-search")
    assert has_element?(view, "#more-logout", "Çıkış yap")
    assert has_element?(view, "#desktop-logout", "Çıkış yap")
    refute has_element?(view, "#header-logout")
    refute html =~ "Ops panel"

    assert has_element?(view, "#view-all", "Notlar")
    assert has_element?(view, "#view-reminders", "Anımsatıcılar")
    assert has_element?(view, "#view-links", "Bağlantılar")
    assert has_element?(view, "#view-passwords", "Şifreler")
  end

  test "unread count sits on Daha and the Mesajlar row", %{conn: conn} do
    a = user!("nav-a")
    b = user!("nav-b")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)
    {:ok, _, _} = Messaging.send_message(a.id, conv.id, "selam")

    conn = Plug.Test.init_test_session(conn, %{user_id: b.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen")

    assert has_element?(view, "#tab-more-badge", "1")
    assert has_element?(view, "#more-messages-badge", "1")
    assert has_element?(view, "#desktop-messages-badge", "1")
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
    assert render_hook(view, "quick_switch", %{"q" => "baglanti"})
  end
end
