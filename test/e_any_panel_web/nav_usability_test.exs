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

  test "Daha menu groups every destination and drops the header logout", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("nav").id})
    {:ok, view, html} = live(conn, ~p"/admin/notingen")

    assert has_element?(view, "#more-sheet")
    assert has_element?(view, "#more-section-gunluk", "Günlük")
    assert has_element?(view, "#more-section-paylasim", "Paylaşım")
    assert has_element?(view, "#more-section-araclar", "Araçlar")
    assert has_element?(view, "#more-section-hesap", "Hesap")

    for {id, label} <- [
          {"messages", "Mesajlar"},
          {"todos", "Yapılacaklar"},
          {"shopping", "Alışveriş"},
          {"links", "Bağlantılar"},
          {"prices", "Fiyatlar"},
          {"files", "Dosyalar"},
          {"calendar", "Takvim"},
          {"feed", "Akış"},
          {"match", "Eşleşme"},
          {"connectors", "Bağla"},
          {"link-save", "Bağlantı kaydet"},
          {"wizard", "Deneme sihirbazı"},
          {"apk", "Uygulama indir"},
          {"profile", "Profil"},
          {"api-tokens", "API anahtarları"},
          {"admin", "Yönetim paneli"}
        ] do
      assert has_element?(view, "#more-#{id}", label)
      assert has_element?(view, "#desktop-nav-#{id}", label)
    end

    assert has_element?(view, "#tab-work", "Bugün")
    assert has_element?(view, "#tab-notingen", "Notlar")
    assert has_element?(view, "#tab-passwords", "Şifreler")
    assert has_element?(view, "#tab-approvals", "Onaylar")
    assert has_element?(view, "#header-search")
    assert has_element?(view, "#more-logout", "Çıkış yap")
    assert has_element?(view, "#desktop-logout", "Çıkış yap")
    refute has_element?(view, "#header-logout")
    refute html =~ "Ops panel"
    refute html =~ "Parolalar"

    for label <- [
          "Dosyalar",
          "Takvim",
          "Bağla · Uygulamalar",
          "Bağlantı kaydet",
          "Deneme sihirbazı",
          "Uygulama indir",
          "Profil",
          "API anahtarları",
          "Yönetim paneli"
        ] do
      assert has_element?(view, "#quick-switcher-results", label)
    end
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
    refute has_element?(view, "#tab-messages-badge")
  end

  test "Bağla page title is distinct from Bağlantılar", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("bagla").id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/baglantilar")
    assert has_element?(view, "#notingen-header", "Bağla · Uygulamalar")
  end

  test "quick switch query finds pages without Turkish diacritics", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user!("ara").id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen")

    assert render_hook(view, "quick_switch", %{"q" => "sifre"})
    assert render_hook(view, "quick_switch", %{"q" => "yonetim"})
    assert render_hook(view, "quick_switch", %{"q" => "bagla"})
  end
end
