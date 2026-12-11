defmodule EAnyPanelWeb.ToolkitLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, ApiTokens, Documents, Panel, Prices, Reminders, Shopping}

  test "sidebar and hub expose the new sections", %{conn: conn} do
    conn = log_in(conn)
    {:ok, dashboard, _} = live(conn, "/admin")
    assert has_element?(dashboard, "#side-documents")
    assert has_element?(dashboard, "#side-reminders")
    assert has_element?(dashboard, "#side-prices")
    render_patch(dashboard, "/admin?tab=bookmarks")
    assert has_element?(dashboard, "#bookmarks-manager-link")

    {:ok, hub, _} = live(log_in(build_conn()), "/admin/notingen")
    assert has_element?(hub, "#mobile-tabbar")
    assert has_element?(hub, "#tab-feed")
    assert has_element?(hub, "#tab-messages")
    assert has_element?(hub, "#tab-notingen")
    assert has_element?(hub, "#tab-approvals")
    assert has_element?(hub, "#desktop-nav")
    assert has_element?(hub, "#desktop-nav-notingen")
    assert has_element?(hub, "#desktop-nav-approvals")
    assert has_element?(hub, "#desktop-nav-messages")
    assert has_element?(hub, "#more-shopping")
    assert has_element?(hub, "#more-prices")
    assert has_element?(hub, "#more-match")
    assert has_element?(hub, "#more-alan")
    assert has_element?(hub, "#mobile-fab")

    {:ok, prices, _} = live(log_in(build_conn()), "/admin/prices")
    assert has_element?(prices, "#desktop-nav")
    assert has_element?(prices, "#desktop-nav-prices")
    assert has_element?(prices, "#mobile-tabbar")
  end

  test "markdown document renders and downloads as a file", %{conn: conn} do
    conn = log_in(conn)
    {:ok, view, _} = live(conn, "/admin/documents")
    view |> element("#new-markdown") |> render_click()

    view
    |> form("#document-form", %{
      document: %{title: "Panel", folder: "sunucu", kind: "markdown", body: "# Panel\n\nkök"}
    })
    |> render_submit()

    assert has_element?(view, "#documents", "Panel")
    [doc] = Documents.list(conn.assigns.current_user_id)
    view |> element("#edit-#{doc.id}") |> render_click()
    assert render(view) =~ "<h1>Panel</h1>"

    download = get(conn, "/admin/documents/#{doc.id}/download")
    assert download.status == 200
    assert download.resp_body =~ "kök"

    upload =
      file_input(view, "#document-upload", :document_file, [
        %{name: "tablo.tsv", content: "ad\tadet\nsüt\t2\n", type: "text/tab-separated-values"}
      ])

    assert render_upload(upload, "tablo.tsv")
    view |> form("#document-upload") |> render_submit()
    assert has_element?(view, "#documents", "tablo")
  end

  test "bookmarks can be added and searched", %{conn: conn} do
    {:ok, view, _} = live(log_in(conn), "/admin/bookmarks")

    view
    |> form("#quick-add-form", %{
      bookmark: %{
        url: "https://example.com/panel",
        title: "Panel bağlantısı",
        folder: "İş",
        tags: "vpn"
      }
    })
    |> render_submit()

    view |> form("#bookmark-search", %{q: "vpn", folder: "İş"}) |> render_change()
    assert has_element?(view, "#bookmarks", "Panel bağlantısı")
    view |> element("#bookmark-export") |> render_click()
    assert_push_event(view, "hub-download", %{name: "yer-imleri.html", body: body})
    assert body =~ "https://example.com/panel"
  end

  test "a past reminder shows in the due list", %{conn: conn} do
    conn = log_in(conn)
    user_id = conn.assigns.current_user_id
    {:ok, view, _} = live(conn, "/admin/reminders")
    past = DateTime.utc_now() |> DateTime.add(-7200, :second)
    local_input = past |> DateTime.add(3 * 3600, :second) |> Calendar.strftime("%Y-%m-%dT%H:%M")

    view
    |> form("#reminder-form", %{
      reminder: %{
        title: "Toplantı",
        due_at: local_input,
        recurrence: "none",
        body: "kısa"
      }
    })
    |> render_submit()

    assert has_element?(view, "#due-reminders", "Toplantı")
    assert has_element?(view, "#reminders", "Türkiye")
    [stored] = Reminders.list_open(user_id)
    assert abs(DateTime.diff(stored.due_at, DateTime.truncate(past, :second))) < 120

    view |> element("#edit-reminder-#{stored.id}") |> render_click()

    view
    |> form("#reminder-form", %{
      reminder: %{
        title: "Toplantı güncel",
        due_at: local_input,
        recurrence: "none",
        body: "kısa"
      }
    })
    |> render_submit()

    assert has_element?(view, "#reminders", "Toplantı güncel")
    assert has_element?(view, "#due-reminders", "Toplantı güncel")

    [reminder] = Reminders.list_open(user_id)
    view |> element("#done-#{reminder.id}") |> render_click()
    assert Reminders.list_open(user_id) == []
  end

  test "shopping list item can be checked", %{conn: conn} do
    conn = log_in(conn)
    user_id = conn.assigns.current_user_id
    {:ok, view, _} = live(conn, "/admin/shopping")
    view |> form("#shopping-list-form", %{list: %{name: "Market"}}) |> render_submit()
    view |> form("#shopping-item-form", %{item: %{name: "Süt", quantity: "2"}}) |> render_submit()
    assert has_element?(view, "#shopping-items", "Süt")
    [item] = Shopping.list_items(user_id)
    view |> element("#toggle-#{item.id}") |> render_click()
    assert [%{checked: true}] = Shopping.list_items(user_id)
    view |> element("#clear-checked") |> render_click()
    assert Shopping.list_items(user_id) == []
  end

  test "price tracker accepts a public product url", %{conn: conn} do
    conn = log_in(conn)
    user_id = conn.assigns.current_user_id
    {:ok, view, _} = live(conn, "/admin/prices")

    view
    |> form("#price-form", %{
      product: %{
        url: "https://shop.example/kablo",
        title: "Kablo",
        target_price: "100",
        currency: "TRY",
        extractor: "auto"
      }
    })
    |> render_submit()

    assert has_element?(view, "#tracked-products", "Kablo")
    assert [_] = Prices.list(user_id)
    assert has_element?(view, "#price-bookmarklet")
    assert has_element?(view, "#watch-product")
    [product] = Prices.list(user_id)
    view |> element("#edit-price-#{product.id}") |> render_click()

    view
    |> form("#price-edit-form", %{
      product: %{title: "Kablo yeni", target_price: "80", currency: "TRY"}
    })
    |> render_submit()

    assert has_element?(view, "#tracked-products", "Kablo yeni")
    [product] = Prices.list(user_id)
    view |> element("#grok-#{product.id}") |> render_click()
    assert has_element?(view, "#grok-open")

    view
    |> form("#grok-reply-form", %{reply: ~s({"amount":"77.50","currency":"TRY"})})
    |> render_submit()

    assert has_element?(view, "#tracked-products", "77.50")
  end

  test "a shared product url fills the price watch form", %{conn: conn} do
    {:ok, view, _} =
      live(log_in(conn), "/admin/prices?url=https://shop.example/urun&title=Paylasilan")

    assert has_element?(
             view,
             "#price-form input[name='product[url]'][value='https://shop.example/urun']"
           )

    assert has_element?(view, "#price-form input[name='product[title]'][value='Paylasilan']")
  end

  test "password page links to Vaultwarden and hides secret values", %{conn: conn} do
    {:ok, _} =
      Panel.create_secret(%{title: "Veritabanı", username: "app", password: "super-secret-value"})

    {:ok, _view, html} = live(log_in(conn), "/admin/passwords")
    assert html =~ "vault.e-any.online"
    assert html =~ "password-choice"
    assert html =~ "Veritabanı"
    refute html =~ "super-secret-value"
  end

  test "api token plaintext is shown once", %{conn: conn} do
    conn = log_in(conn)
    user_id = conn.assigns.current_user_id
    {:ok, view, _} = live(conn, "/admin/api-tokens")
    view |> form("#api-token-form", %{token: %{name: "Asistan"}}) |> render_submit()
    html = render(view)
    assert html =~ "fresh-api-token"
    [_, raw] = Regex.run(~r/value="(eany_[^"]+)"/, html)
    view |> element("#dismiss-token") |> render_click()
    refute render(view) =~ raw
    assert [_] = ApiTokens.list(user_id)
  end

  test "share target page is authenticated", %{conn: conn} do
    assert redirected_to(get(conn, "/admin/links/save?url=https://example.com")) == "/login"
  end

  defp log_in(conn) do
    user =
      Accounts.create_user!(%{
        email: "live#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    Plug.Conn.assign(conn, :current_user_id, user.id)
  end
end
