defmodule EAnyPanelWeb.AkisLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Akis, Capabilities}

  setup do
    Application.put_env(:e_any_panel, :link_preview_fun, fn url ->
      {:ok,
       %{
         url: url,
         domain: "example.com",
         title: "Paylaşılan video",
         description: "önizleme",
         image_url: nil,
         favicon_url: nil,
         status: "ok"
       }}
    end)

    Application.put_env(:e_any_panel, :akis_http_fun, fn _url ->
      {:ok,
       """
       <rss version="2.0"><channel>
         <title>Canlı kaynak</title>
         <item><title>RSS başlık</title><link>https://example.com/live</link><guid>g1</guid></item>
       </channel></rss>
       """}
    end)

    on_exit(fn ->
      Application.delete_env(:e_any_panel, :link_preview_fun)
      Application.delete_env(:e_any_panel, :akis_http_fun)
    end)

    :ok
  end

  defp user! do
    Accounts.create_user!(%{
      email: "akislv#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "notes home stays clean and akis redirects until enabled", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#notes-home")
    refute has_element?(home, "#akis-home")
    refute has_element?(home, "#more-akis")
    refute has_element?(home, "#active-nav-akis")

    assert {:error, {:live_redirect, %{to: "/admin/notingen/moduller"}}} =
             live(conn, ~p"/admin/notingen/akis")
  end

  test "pin, rss, publish, vote, note, pin self and send", %{conn: conn} do
    user = user!()

    peer =
      Accounts.create_user!(%{
        email: "akispeer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _} = Capabilities.enable(user.id, "akis")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#more-akis")
    assert has_element?(home, "#active-nav-akis")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/akis")
    assert has_element?(view, "#akis-home")
    assert has_element?(view, "#akis-tab-benim")
    assert has_element?(view, "#akis-pin-form")
    assert has_element?(view, "#akis-rss-form")

    view
    |> form("#akis-rss-form", rss: %{url: "https://example.com/feed.xml"})
    |> render_submit()

    assert has_element?(view, "#akis-feed-list")
    html = render(view)
    assert html =~ "RSS başlık" or html =~ "Canlı kaynak"

    view
    |> form("#akis-pin-form", pin: %{url: "https://example.com/watch"})
    |> render_submit()

    [card | _] = Akis.list_personal(user.id)
    assert has_element?(view, "#akis-vote-item-#{card.record_id}")
    assert has_element?(view, "#akis-note-item-#{card.record_id}")
    assert has_element?(view, "#akis-pin-item-#{card.record_id}")
    assert has_element?(view, "#akis-send-item-#{card.record_id}")
    assert has_element?(view, "#akis-actions-item-#{card.record_id}")

    view |> element("#akis-vote-item-#{card.record_id}") |> render_click()
    view |> element("#akis-note-item-#{card.record_id}") |> render_click()

    view
    |> form("#akis-note-form-item-#{card.record_id}", margin: %{body: "kenar notu"})
    |> render_submit()

    view |> element("#akis-publish-#{card.record_id}") |> render_click()

    {:ok, shared, _} = live(conn, ~p"/admin/notingen/akis?tab=ortak")
    assert has_element?(shared, "#akis-idea-form")
    assert has_element?(shared, "#akis-filter-category")
    assert has_element?(shared, "#akis-filter-sort")

    shared
    |> form("#akis-idea-form",
      idea: %{title: "Yeni fikir", body: "kısa", category: "Fikir", tags: "#Fikri"}
    )
    |> render_submit()

    html = render(shared)
    assert html =~ "Yeni fikir"

    {:ok, personal, _} = live(conn, ~p"/admin/notingen/akis")
    pinned = Enum.find(Akis.list_personal(user.id), &(&1.url == "https://example.com/watch"))
    personal |> element("#akis-send-item-#{pinned.record_id}") |> render_click()
    assert has_element?(personal, "#akis-send-form-item-#{pinned.record_id}")

    personal
    |> form("#akis-peer-search-item-#{pinned.record_id}", %{q: peer.email})
    |> render_change()

    personal
    |> form("#akis-send-form-item-#{pinned.record_id}", send: %{peer_id: peer.id, note: "bak"})
    |> render_submit()

    {:ok, again, _} = live(conn, ~p"/admin/notingen/akis")
    again |> element("#akis-pin-item-#{pinned.record_id}") |> render_click()
    {path, _} = assert_redirect(again)
    assert path =~ ~r|/admin/notingen/n/\d+|
  end

  test "share handler pins when module is on", %{conn: conn} do
    user = user!()
    {:ok, _} = Capabilities.enable(user.id, "akis")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    conn = get(conn, "/admin/notingen/akis/paylas?url=https://example.com/share-me")
    assert redirected_to(conn) == "/admin/notingen/akis"
    assert Enum.any?(Akis.list_personal(user.id), &(&1.url == "https://example.com/share-me"))
  end
end
