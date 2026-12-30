defmodule EAnyPanelWeb.NoteOpenSaveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Content, Hub}

  defp admin do
    Accounts.create_user!(%{
      email: "open#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "notes list card opens and direct note URL loads", %{conn: conn} do
    user = admin()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "SAP erisim destek",
        "body" => "# SAP erisim / destek\n\n- [ ] Yetkiyi kontrol et",
        "status" => "open",
        "tags" => "sap-erisim"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, list, _} = live(conn, "/admin/notingen")
    assert has_element?(list, "#simple-note-#{note.id}")
    assert has_element?(list, "#open-note-#{note.id}")

    list |> element("#open-note-#{note.id}") |> render_click()
    assert_patch(list, "/admin/notingen/n/#{note.id}")
    assert has_element?(list, "#note-editor-page")
    assert has_element?(list, "#case-track")
    assert has_element?(list, "#case-pending-step")

    {:ok, direct, html} = live(conn, "/admin/notingen/n/#{note.id}")
    assert has_element?(direct, "#note-editor-page")
    refute html =~ "Internal Server Error"

    conn = get(conn, "/admin/notingen/n/#{note.id}")
    assert conn.status == 200
  end

  test "missing note URL does not 500 and card click stays in the app", %{conn: conn} do
    user = admin()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "SAP kart",
        "body" => "kayit",
        "status" => "open"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, list, _} = live(conn, "/admin/notingen")
    Hub.delete(user.id, note.id)

    list |> element("#open-note-#{note.id}") |> render_click()
    assert_redirect(list, "/admin/notingen")

    {:ok, home, _} = live(conn, "/admin/notingen")
    assert has_element?(home, "#notes-home")

    assert {:error, {:live_redirect, %{to: "/admin/notingen"}}} =
             live(conn, "/admin/notingen/n/#{note.id}")

    conn = get(recycle(conn), "/admin/notingen/n/abc")
    assert conn.status in [200, 302]
  end

  test "note still opens when link preview raises", %{conn: conn} do
    user = admin()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "SAP kaynak",
        "body" => "https://example.com/support/ticket",
        "status" => "open"
      })

    Application.put_env(:e_any_panel, :link_preview_fun, fn _url ->
      raise "preview boom"
    end)

    on_exit(fn -> Application.delete_env(:e_any_panel, :link_preview_fun) end)

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, list, _} = live(conn, "/admin/notingen")
    assert has_element?(list, "#simple-note-#{note.id}")

    list |> element("#open-note-#{note.id}") |> render_click()
    assert_patch(list, "/admin/notingen/n/#{note.id}")
    assert has_element?(list, "#note-editor-page")

    {:ok, direct, _} = live(conn, "/admin/notingen/n/#{note.id}")
    assert has_element?(direct, "#note-editor-page")
  end

  test "failed oversized save is visible and keeps the last good body", %{conn: conn} do
    user = admin()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Kayit",
        "body" => "ilk",
        "status" => "open"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, "/admin/notingen/n/#{note.id}")

    render_hook(view, "autosave_note", %{
      "body" => String.duplicate("a", 200_001),
      "title" => "Kayit",
      "expected_rev" => note.rev
    })

    assert has_element?(view, "#note-save-banner")
    assert has_element?(view, "#editor-status[data-state=error]")
    assert Hub.get(user.id, note.id).body == "ilk"
  end

  test "stale autosave shows conflict and title save keeps newer body", %{conn: conn} do
    user = admin()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "SAP kayit",
        "body" => "ilk kayit",
        "status" => "open"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, stale, _} = live(conn, "/admin/notingen/n/#{note.id}")

    {:ok, _} =
      Hub.save(user.id, note.id, %{
        "body" => "ilk kayit\n\nikinci ek",
        "expected_rev" => note.rev
      })

    render_hook(stale, "autosave_note", %{
      "body" => "ilk kayit\n\nyerel ek",
      "title" => "SAP kayit",
      "expected_rev" => note.rev
    })

    assert has_element?(stale, "#note-save-conflict")
    assert Hub.get(user.id, note.id).body == "ilk kayit\n\nikinci ek"

    render_hook(stale, "update_meta", %{"note" => %{"title" => "SAP kayit 2", "tags" => ""}})
    saved = Hub.get(user.id, note.id)
    assert saved.title == "SAP kayit 2"
    assert saved.body == "ilk kayit\n\nikinci ek"
  end

  test "SAP access template creates a tracked note", %{conn: conn} do
    user = admin()
    Content.ensure_builtins!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    assert has_element?(view, "#tpl-sap-erisim")
    view |> element("#tpl-sap-erisim") |> render_click()
    path = assert_patch(view)
    assert path =~ ~r|/admin/notingen/n/\d+|
    assert has_element?(view, "#case-track")
    assert has_element?(view, "#case-status-open")
    assert has_element?(view, "#case-source-url")
    assert has_element?(view, "#case-fee-decision")
    assert has_element?(view, "#case-history")

    view |> element("#case-status-waiting") |> render_click()
    assert has_element?(view, "#case-status-waiting.is-active")

    view
    |> form("#case-source-form", %{url: "https://example.com/support/1"})
    |> render_submit()

    [note] = Hub.list(user.id, "note", "SAP", "")
    assert note.url == "https://example.com/support/1"
    assert note.status == "waiting"
    assert note.tags =~ "sap-erisim"
    refute note.body =~ "password"
  end

  test "new note title and body save, then list card and direct URL reopen", %{conn: conn} do
    user = admin()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    view |> element("#desktop-new-note") |> render_click()
    path = assert_patch(view)
    assert path =~ ~r|/admin/notingen/n/\d+|
    assert has_element?(view, "#note-editor-page")
    id = path |> String.split("/") |> List.last() |> String.to_integer()

    render_hook(view, "update_meta", %{"note" => %{"title" => "Yeni not baslik", "tags" => ""}})
    assert Hub.get(user.id, id).title == "Yeni not baslik"

    render_hook(view, "autosave_note", %{
      "body" => "ilk satir kayit\nikinci satir devam",
      "title" => "Yeni not baslik",
      "expected_rev" => Hub.get(user.id, id).rev
    })

    saved = Hub.get(user.id, id)
    assert saved.body == "ilk satir kayit\nikinci satir devam"
    assert has_element?(view, "#note-editor-page")

    {:ok, list, html} = live(conn, "/admin/notingen")
    assert has_element?(list, "#simple-note-#{id}")
    assert html =~ "ilk satir"

    list |> element("#open-note-#{id}") |> render_click()
    assert_patch(list, path)
    assert has_element?(list, "#note-editor-page")
    assert render(list) =~ "ikinci satir"

    conn = get(conn, path)
    assert conn.status == 200
    refute conn.resp_body =~ "Internal Server Error"
  end

  test "partial body stays on the list when a later open extra fails", %{conn: conn} do
    user = admin()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Kismi",
        "body" => "govde basi https://example.com/x",
        "status" => "open"
      })

    Application.put_env(:e_any_panel, :link_preview_fun, fn _url ->
      raise "preview boom"
    end)

    on_exit(fn -> Application.delete_env(:e_any_panel, :link_preview_fun) end)

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, list, html} = live(conn, "/admin/notingen")
    assert has_element?(list, "#simple-note-#{note.id}")
    assert html =~ "govde basi"

    {:ok, direct, _} = live(conn, "/admin/notingen/n/#{note.id}")
    assert has_element?(direct, "#note-editor-page")
    assert Hub.get(user.id, note.id).body == "govde basi https://example.com/x"
  end

  test "secret-looking source links are rejected", %{conn: conn} do
    user = admin()
    {:ok, note} = Content.create_from_template(user.id, "sap-erisim")
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, "/admin/notingen/n/#{note.id}")

    view
    |> form("#case-source-form", %{url: "https://example.com/activate?token=abc"})
    |> render_submit()

    assert Hub.get(user.id, note.id).url in [nil, ""]
  end
end
