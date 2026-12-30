defmodule EAnyPanelWeb.HomeLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Ecto.Query
  alias EAnyPanel.{Accounts, Hub, PersonalPasswords, Repo}

  defp user(role) do
    Accounts.create_user!(%{
      email: "home#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: role
    })
  end

  test "notes home shows new tabs, device vault and creates an autosaved note", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    assert has_element?(view, "#mobile-tabbar")
    assert has_element?(view, "#tab-notingen")
    assert has_element?(view, "#tab-inbox")
    assert has_element?(view, "#tab-more-summary", "Me")
    refute has_element?(view, "#tab-reminders")
    refute has_element?(view, "#tab-calendar")
    refute has_element?(view, "#tab-links")
    assert has_element?(view, "#desktop-nav-notingen")
    assert has_element?(view, "#desktop-nav-inbox")
    assert has_element?(view, "#desktop-nav-passwords")
    assert has_element?(view, "#more-passwords")
    assert has_element?(view, "#more-messages")
    assert has_element?(view, "#view-reminders")
    assert has_element?(view, "#view-links")
    assert has_element?(view, "#view-calendar")
    refute has_element?(view, "#more-shopping")
    refute has_element?(view, "#more-feed")
    assert has_element?(view, "#quick-switcher")
    assert has_element?(view, "#device-vault-notes")
    assert has_element?(view, "#mobile-fab")
    assert has_element?(view, "#notes-home")
    assert has_element?(view, "#quick-capture")
    assert has_element?(view, "#quick-note-input")

    assert has_element?(view, "#simple-notes.ntg-masonry") ||
             has_element?(view, "#simple-notes")

    view |> element("#mobile-fab") |> render_click()
    path = assert_patch(view)
    assert path =~ ~r|/admin/notingen/n/\d+|
    assert has_element?(view, "#note-editor-page")
    assert has_element?(view, "#note-title-input")
    note = hd(Hub.list(admin.id, "note", "", ""))
    assert has_element?(view, "#note-meta-form-#{note.id}")
    assert has_element?(view, "#note-editor-modes")
    assert has_element?(view, "#editor-mode-visual")
    assert has_element?(view, "#editor-mode-source")
    assert has_element?(view, "#note-editor-toolbar")
    assert has_element?(view, "#slash-menu")
    assert has_element?(view, "[data-editor-source]")
    assert has_element?(view, "#note-share-box")
    assert has_element?(view, "#note-visibility", "Gizli")
    assert has_element?(view, "#open-share-sheet")
    refute has_element?(view, "#delete-note-#{note.id}")
    assert has_element?(view, "#note-editor-source-#{note.id}")

    render_hook(view, "autosave_note", %{
      "body" => "# Alışveriş\n\n- süt",
      "title" => "Yeni not"
    })

    updated = Hub.get!(admin.id, note.id)
    assert updated.title == "Alışveriş"
    assert updated.visibility == "private"

    view |> element("#open-share-sheet") |> render_click()
    assert has_element?(view, "#share-sheet")
    assert has_element?(view, "#send-note-message")
    assert has_element?(view, "#peer-search-input")
    assert has_element?(view, "#send-password-approval")
    assert has_element?(view, "#share-segments")
    assert has_element?(view, "#share-public", "Bağlantıyla paylaş")
    view |> element("#share-public") |> render_click()
    assert has_element?(view, "#share-confirm")
    view |> element("#confirm-share") |> render_click()
    assert has_element?(view, "#note-visibility", "Açık")
    view |> element("#open-share-sheet") |> render_click()
    view |> element("#unshare-note") |> render_click()
    assert has_element?(view, "#note-visibility", "Gizli")
  end

  test "share url query captures into links view", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})

    assert {:error, {:live_redirect, %{to: to}}} =
             live(conn, "/admin/notingen?url=https://example.com/captured&title=Ornek")

    assert to == "/admin/notingen?view=links"
    {:ok, view, html} = live(conn, to)
    assert has_element?(view, "#view-links")
    assert html =~ "example.com" or html =~ "Ornek" or html =~ "Bağlantı"
  end

  test "paste capture hook saves a link", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    render_hook(view, "capture_paste", %{"text" => "https://paste.example/item"})
    assert_patch(view, "/admin/notingen?view=links")
  end

  test "tag query param filters notes search", %{conn: conn} do
    admin = user("admin")

    {:ok, tagged} =
      Hub.save(admin.id, nil, %{
        "kind" => "note",
        "title" => "Sprint board",
        "body" => "tagged",
        "tags" => "sprint",
        "status" => "open"
      })

    {:ok, other} =
      Hub.save(admin.id, nil, %{
        "kind" => "note",
        "title" => "Unrelated",
        "body" => "plain",
        "tags" => "",
        "status" => "open"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, html} = live(conn, "/admin/notingen?tag=sprint")

    assert html =~ ~s(value="sprint")
    assert has_element?(view, "#simple-note-#{tagged.id}")
    refute has_element?(view, "#simple-note-#{other.id}")
  end

  test "command field run creates a note and navigates", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    assert has_element?(view, "#quick-switcher")
    render_hook(view, "quick_switch", %{"q" => "#sprint"})

    assert {:error, {:live_redirect, %{to: to}}} =
             render_hook(view, "quick_switch_run", %{
               "run" => "note",
               "payload" => %{"title" => "From command", "body" => "", "tags" => "cmd"}
             })

    assert to =~ ~r|/admin/notingen/n/\d+|
    assert [%{title: "From command", tags: tags}] = Hub.list(admin.id, "note", "From command", "")
    assert tags =~ "cmd"
  end

  test "long-press action sheet opens pin and delete for a note", %{conn: conn} do
    admin = user("admin")

    {:ok, note} =
      Hub.save(admin.id, nil, %{
        "kind" => "note",
        "title" => "Uzun bas",
        "body" => "sheet",
        "status" => "open"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    assert has_element?(view, "#simple-note-#{note.id}[data-long-press-event=open_note_actions]")
    render_hook(view, "open_note_actions", %{"id" => to_string(note.id)})
    assert has_element?(view, "#note-actions")
    assert has_element?(view, "#sheet-open-#{note.id}")
    assert has_element?(view, "#sheet-pin-#{note.id}")
    assert has_element?(view, "#sheet-delete-#{note.id}")
    view |> element("#note-actions") |> render_click()
    refute has_element?(view, "#note-actions")
  end

  test "send note message posts hub_entry card to peer", %{conn: conn} do
    admin = user("admin")

    peer =
      Accounts.create_user!(%{
        email: "peer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")
    view |> element("#mobile-fab") |> render_click()
    note = hd(Hub.list(admin.id, "note", "", ""))

    view |> element("#open-share-sheet") |> render_click()
    assert has_element?(view, "#send-peer-#{peer.id}")

    {:ok, msg_view, html} =
      view
      |> element("#send-peer-#{peer.id}")
      |> render_click()
      |> follow_redirect(conn)

    assert html =~ "Not:" or has_element?(msg_view, "#msg-note-#{note.id}") or
             Repo.exists?(
               from m in EAnyPanel.Messaging.Message,
                 where: m.attachment_type == "hub_entry" and m.attachment_id == ^note.id
             )

    assert Repo.exists?(
             from m in EAnyPanel.Messaging.Message,
               where: m.attachment_type == "hub_entry" and m.attachment_id == ^note.id
           )
  end

  test "mobile layout containers guard horizontal overflow", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, html} = live(conn, "/admin/notingen")

    assert html =~ "overflow-x-hidden"
    assert has_element?(view, "#notingen-shell")
    assert has_element?(view, "#notes-home")

    view |> element("#mobile-fab") |> render_click()
    html = render(view)
    assert has_element?(view, "#note-editor-page")
    assert html =~ "note-editor-toolbar"
    assert html =~ "overflow-x-hidden"
  end

  test "password page forbids sharing and keeps values encrypted", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, html} = live(conn, "/admin/passwords")
    assert html =~ "cannot be shared"
    assert has_element?(view, "#saved-passwords")
    assert has_element?(view, "#new-password-btn")
    refute has_element?(view, "#password-page-form")
    assert has_element?(view, "#device-vault-passwords")
    refute html =~ "gizli-deger"

    view |> element("#new-password-btn") |> render_click()

    view
    |> form("#password-page-form")
    |> render_submit(%{
      password: %{
        title: "Posta",
        username: "ilker",
        password: "gizli-deger",
        url: "https://mail.example"
      }
    })

    [saved] = PersonalPasswords.list(admin.id)
    refute render(view) =~ "gizli-deger"

    encrypted =
      Repo.query!("SELECT password FROM personal_passwords WHERE id = $1", [saved.id]).rows
      |> hd()
      |> hd()

    refute encrypted =~ "gizli-deger"

    html = view |> element("#saved-passwords") |> render()
    refute html =~ "Paylaş"
  end

  test "lists messages feed and match stubs are reachable", %{conn: conn} do
    admin = user("admin")

    peer =
      Accounts.create_user!(%{
        email: "peer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})

    {:ok, todos, _} = live(conn, "/admin/notingen?view=reminders")
    assert has_element?(todos, "#add-due-todo")

    {:ok, messages, _} = live(conn, "/admin/messages")
    assert has_element?(messages, "#messages-home")
    assert has_element?(messages, "#conversation-list")
    assert has_element?(messages, "#messages-new")
    messages |> element("#messages-new") |> render_click()
    assert has_element?(messages, "#peer-search")
    messages |> form("#peer-search", %{q: peer.email}) |> render_change()
    assert has_element?(messages, "#peer-#{peer.id}")
    messages |> element("#peer-#{peer.id}") |> render_click()
    path = assert_patch(messages)
    assert path =~ ~r|/admin/messages/\d+|
    assert has_element?(messages, "#chat-thread")
    assert has_element?(messages, "#chat-composer")

    {:ok, feed, _} = live(conn, "/admin/feed")
    assert has_element?(feed, "#feed-home")

    {:ok, match, _} = live(conn, "/admin/match")
    assert has_element?(match, "#match-home")
  end

  test "quick capture opens a focused editor note", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen")

    view
    |> form("#quick-capture", %{body: "Buy oat milk"})
    |> render_submit()

    path = assert_patch(view)
    assert path =~ ~r|/admin/notingen/n/\d+|
    assert has_element?(view, "#note-editor-page")
    assert has_element?(view, "#note-title-input")

    [saved] = Hub.list(admin.id, "note", "", "")
    assert saved.body =~ "Buy oat milk"
  end

  test "note menu can turn optional markdown copy on", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})

    {:ok, note} =
      Hub.save(admin.id, nil, %{
        "kind" => "note",
        "title" => "Ajan notu",
        "body" => "DOX",
        "status" => "open"
      })

    {:ok, view, _} = live(conn, ~p"/admin/notingen/n/#{note.id}")
    view |> element("#note-menu-btn-#{note.id}") |> render_click()
    assert has_element?(view, "#note-md-mirror-open")

    view |> element("#note-md-mirror-open") |> render_click()
    assert has_element?(view, "#md-mirror-sheet")
    assert has_element?(view, "#md-mirror-enable")
    assert has_element?(view, "#md-mirror-folder-ajanlar")
    assert has_element?(view, "#md-mirror-pick-folder")
    assert has_element?(view, "#md-mirror-download")

    view |> element("#md-mirror-folder-ajanlar") |> render_click()
    updated = Hub.get!(admin.id, note.id)
    assert updated.md_mirror
    assert updated.md_folder == "ajanlar"
    assert has_element?(view, "#note-md-mirror-status")
  end

  test "viewer can open their own notes", %{conn: conn} do
    viewer = user("viewer")

    assert {:ok, view, _html} =
             live(Plug.Test.init_test_session(conn, %{user_id: viewer.id}), "/admin/notingen")

    assert has_element?(view, "#notes-home")
  end
end
