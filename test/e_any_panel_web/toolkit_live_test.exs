defmodule EAnyPanelWeb.ToolkitLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, ApiTokens, Documents, Panel, Prices}

  test "sidebar and hub expose NOTINGEN sections", %{conn: conn} do
    conn = log_in(conn)
    {:ok, dashboard, _} = live(conn, "/admin/dashboard")
    assert has_element?(dashboard, "#side-documents")
    assert has_element?(dashboard, "#side-reminders")
    assert has_element?(dashboard, "#side-prices")

    {:ok, hub, _} = live(log_in(build_conn()), "/admin/notingen")
    assert has_element?(hub, "#mobile-tabbar")
    assert has_element?(hub, "#tab-work")
    assert has_element?(hub, "#tab-passwords")
    assert has_element?(hub, "#tab-notingen")
    assert has_element?(hub, "#tab-approvals")
    assert has_element?(hub, "#desktop-nav")
    assert has_element?(hub, "#desktop-nav-work")
    assert has_element?(hub, "#desktop-nav-notingen")
    assert has_element?(hub, "#desktop-nav-passwords")
    assert has_element?(hub, "#desktop-nav-approvals")
    assert has_element?(hub, "#more-messages")
    assert has_element?(hub, "#more-shopping")
    assert has_element?(hub, "#more-prices")
    assert has_element?(hub, "#more-feed")
    assert has_element?(hub, "#more-match")
    refute has_element?(hub, "#more-alan")
    assert has_element?(hub, "#mobile-fab")

    {:ok, prices, html} = live(log_in(build_conn()), "/admin/notingen?view=prices")
    assert has_element?(prices, "#add-price")
    assert has_element?(prices, "#watch-product")
    assert html =~ "Fiyatlar" or has_element?(prices, "#view-blocks")
  end

  test "markdown document migrates into NOTINGEN and still downloads", %{conn: conn} do
    conn = log_in(conn)
    user_id = conn.assigns.current_user_id

    {:ok, doc} =
      Documents.save(user_id, nil, %{
        "title" => "Panel",
        "folder" => "sunucu",
        "kind" => "markdown",
        "body" => "# Panel\n\nkök"
      })

    download = get(conn, "/admin/documents/#{doc.id}/download")
    assert download.status == 200
    assert download.resp_body =~ "kök"

    assert redirected_to(get(conn, "/admin/documents")) == "/admin/notingen"
  end

  test "links and shopping live inside NOTINGEN views", %{conn: conn} do
    conn = log_in(conn)
    {:ok, links, _} = live(conn, "/admin/notingen?view=links")

    links
    |> form("#add-link", %{url: "https://example.com/panel", title: "Panel bağlantısı"})
    |> render_submit()

    assert has_element?(links, "#view-blocks", "Panel bağlantısı")

    {:ok, shop, _} = live(log_in(build_conn()), "/admin/notingen?view=shopping")

    shop
    |> form("#add-shopping-item", %{text: "Süt", quantity: "2"})
    |> render_submit()

    assert has_element?(shop, "#view-blocks", "Süt")
  end

  test "todos with due date show in Yapılacaklar / Bugün", %{conn: conn} do
    conn = log_in(conn)
    {:ok, view, _} = live(conn, "/admin/notingen?view=todos")

    view
    |> form("#add-due-todo", %{text: "Toplantı"})
    |> render_submit()

    assert has_element?(view, "#view-blocks", "Toplantı")
  end

  test "price tracker accepts a public product url in NOTINGEN", %{conn: conn} do
    conn = log_in(conn)
    user_id = conn.assigns.current_user_id
    {:ok, view, _} = live(conn, "/admin/notingen?view=prices")

    view
    |> form("#add-price", %{
      url: "https://shop.example/kablo",
      title: "Kablo",
      target_price: "100",
      currency: "TRY"
    })
    |> render_submit()

    assert has_element?(view, "#view-blocks", "Kablo")
    assert [_] = Prices.list(user_id)
    assert has_element?(view, "#watch-product")
  end

  test "a shared product url fills the NOTINGEN price form", %{conn: conn} do
    {:ok, view, _} =
      live(
        log_in(conn),
        "/admin/notingen?view=prices&url=https://shop.example/urun&title=Paylasilan"
      )

    assert has_element?(view, "#add-price input[name='url'][value='https://shop.example/urun']")
    assert has_element?(view, "#add-price input[name='title'][value='Paylasilan']")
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
