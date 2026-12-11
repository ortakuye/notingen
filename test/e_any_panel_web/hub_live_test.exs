defmodule EAnyPanelWeb.HubLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Hub, Repo}

  defp user(role) do
    Accounts.create_user!(%{
      email: "hub#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: role
    })
  end

  test "note validates without saving, edits one record and exports", %{conn: conn} do
    admin = user("admin")
    conn = Plug.Test.init_test_session(conn, %{user_id: admin.id})
    {:ok, view, _} = live(conn, "/admin/notingen/alan")
    view |> element("#new-entry") |> render_click()

    view
    |> form("#hub-entry-form")
    |> render_change(%{hub_entry: %{title: "Draft", body: "# Test", kind: "note"}})

    assert Hub.list(admin.id, "note", "", "") == []

    view
    |> form("#hub-entry-form")
    |> render_submit(%{hub_entry: %{title: "Note", body: "# Test", kind: "note", status: "open"}})

    [entry] = Hub.list(admin.id, "note", "", "")
    view |> element("#edit-#{entry.id}") |> render_click()

    view
    |> form("#hub-entry-form")
    |> render_submit(%{hub_entry: %{title: "Changed", body: "Revised"}})

    assert [%{id: id, title: "Changed"}] = Hub.list(admin.id, "note", "", "")
    assert id == entry.id
    view |> element("#export-entries") |> render_click()
    assert_push_event(view, "hub-download", %{name: "NOTINGEN-note.md", body: body})
    assert body =~ "Revised"

    encrypted =
      Repo.query!("SELECT body FROM hub_entries WHERE id = $1", [id]).rows |> hd() |> hd()

    refute encrypted =~ "Revised"
  end

  test "activity totals follow month and category", %{conn: conn} do
    admin = user("admin")

    for {date, minutes} <- [{"2026-12-03", 90}, {"2026-11-03", 120}] do
      {:ok, _} =
        Hub.save(admin.id, nil, %{
          kind: "activity",
          title: "Meeting",
          category: "Köksan",
          work_date: date,
          minutes: minutes
        })
    end

    {:ok, view, _} =
      live(Plug.Test.init_test_session(conn, %{user_id: admin.id}), "/admin/notingen/alan")

    view |> element("#tab-activity") |> render_click()
    view |> form("#hub-filter") |> render_change(%{q: "Köksan", month: "2026-12"})
    assert has_element?(view, "#monthly-summary", "1.5")
    assert [%{minutes: 90}] = Hub.list(admin.id, "activity", "Köksan", "2026-12")
  end

  test "owner isolation and viewer access", %{conn: conn} do
    first = user("admin")
    second = user("admin")
    {:ok, entry} = Hub.save(first.id, nil, %{title: "Private", kind: "note", body: "secret body"})
    assert Hub.list(second.id, "note", "", "") == []
    assert_raise Ecto.NoResultsError, fn -> Hub.get!(second.id, entry.id) end
    viewer = user("viewer")

    assert {:error, {:redirect, %{to: "/admin"}}} =
             live(
               Plug.Test.init_test_session(conn, %{user_id: viewer.id}),
               "/admin/notingen/alan"
             )
  end

  test "link validation rejects executable URLs" do
    admin = user("admin")

    assert {:error, _} =
             Hub.save(admin.id, nil, %{kind: "link", title: "Bad", url: "javascript:alert(1)"})

    assert {:error, _} = Hub.save(admin.id, nil, %{kind: "activity", title: "Bad", minutes: -1})
  end

  test "mobile chrome and Bitwarden vault link stay external", %{conn: conn} do
    admin = user("admin")

    {:ok, view, html} =
      live(Plug.Test.init_test_session(conn, %{user_id: admin.id}), "/admin/notingen/alan")

    assert has_element?(view, "#hub-mobile-actions")
    assert has_element?(view, "#bitwarden-link")
    assert has_element?(view, "#notingen-motto", "NOTINGEN matters")
    assert html =~ "vault.e-any.online"
    refute html =~ "vault.bitwarden.com"
  end

  test "DURUM.md bridge imports new activity ids without silent overwrite", %{conn: conn} do
    admin = user("admin")

    {:ok, view, html} =
      live(Plug.Test.init_test_session(conn, %{user_id: admin.id}), "/admin/notingen/alan")

    assert html =~ "notingen-customers"
    assert has_element?(view, "#customer-Gratis")

    md = """
    | Kayıt ID | Tarih | Yapılan iş | Süre (saat) | Sonuç | Sonraki adım |
    | --- | --- | --- | --- | --- | --- |
    | GRA-20261203-001 | 2026-12-03 | KE5Z talebi | Belirtilmedi | Talep | İncele |
    """

    view
    |> form("#durum-form")
    |> render_submit(%{durum: %{customer: "Gratis", body: md}})

    assert has_element?(view, "#bridge-preview")
    view |> element("#bridge-import") |> render_click()

    assert [%{external_id: "GRA-20261203-001", category: "Gratis"}] =
             Hub.list(admin.id, "activity", "", "")

    changed = String.replace(md, "KE5Z talebi", "KE5Z değişti")

    view
    |> form("#durum-form")
    |> render_submit(%{durum: %{customer: "Gratis", body: changed}})

    view |> element("#bridge-import") |> render_click()
    assert has_element?(view, "#bridge-conflicts")
    assert [%{title: title}] = Hub.list(admin.id, "activity", "", "")
    assert title =~ "KE5Z talebi"
  end

  test "price drops appear on the hub", %{conn: conn} do
    admin = user("admin")

    {:ok, product} =
      EAnyPanel.Prices.create(admin.id, %{
        "url" => "https://shop.example/drop",
        "title" => "Düşen kablo",
        "target_price" => "2000",
        "currency" => "TRY"
      })

    html =
      ~s(<meta property="product:price:amount" content="900"><meta property="product:price:currency" content="TRY">)

    {:ok, checked} = EAnyPanel.Prices.refresh(product, fetch: fn _ -> {:ok, html} end)
    assert checked.price_drop

    {:ok, view, _} =
      live(Plug.Test.init_test_session(conn, %{user_id: admin.id}), "/admin/notingen/alan")

    assert has_element?(view, "#hub-price-drops", "Düşen kablo")
  end

  test "opened note renders markdown and escapes raw html", %{conn: conn} do
    admin = user("admin")

    {:ok, entry} =
      Hub.save(admin.id, nil, %{
        kind: "note",
        title: "Markdown",
        body: "# Başlık\n\n<script>alert(1)</script>"
      })

    {:ok, view, _} =
      live(Plug.Test.init_test_session(conn, %{user_id: admin.id}), "/admin/notingen/alan")

    html =
      view
      |> element("button[phx-click=view][phx-value-id='#{entry.id}']")
      |> render_click()

    assert html =~ "<h1>Başlık</h1>"
    assert has_element?(view, "#hub-note-body")
    refute html =~ "<script>alert(1)</script>"
  end

  test "Markdown uploads become editable notes", %{conn: conn} do
    admin = user("admin")

    {:ok, view, _} =
      live(Plug.Test.init_test_session(conn, %{user_id: admin.id}), "/admin/notingen/alan")

    upload =
      file_input(view, "#markdown-import", :markdown, [
        %{name: "meeting.md", content: "# Meeting\nNotes", type: "text/markdown"}
      ])

    assert render_upload(upload, "meeting.md") =~ "meeting.md"
    view |> form("#markdown-import") |> render_submit()
    assert [%{title: "meeting", body: "# Meeting\nNotes"}] = Hub.list(admin.id, "note", "", "")
  end

  test "existing panel note edit updates same record and critical bodies stay hidden", %{
    conn: conn
  } do
    admin = user("admin")

    {:ok, entry} =
      EAnyPanel.Panel.create_note(%{title: "Existing", body: "Before", is_critical: false})

    {:ok, critical} =
      EAnyPanel.Panel.create_note(%{
        title: "Locked",
        body: "private-test-body",
        is_critical: true
      })

    {:ok, view, _} =
      live(Plug.Test.init_test_session(conn, %{user_id: admin.id}), "/admin?tab=notes")

    refute has_element?(view, "p", "private-test-body")

    view
    |> element("button[phx-click=open_note_modal][phx-value-id='#{critical.id}']")
    |> render_click()

    refute has_element?(view, "#note-form")

    view
    |> element("button[phx-click=open_note_modal][phx-value-id='#{entry.id}']")
    |> render_click()

    view
    |> form("#note-form")
    |> render_submit(%{note: %{title: "Existing revised", body: "After"}})

    assert EAnyPanel.Panel.get_note(entry.id).body == "After"
    assert length(EAnyPanel.Panel.list_notes()) == 2
    assert Enum.any?(EAnyPanel.Panel.search("After").notes, &(&1.id == entry.id))
    refute Enum.any?(EAnyPanel.Panel.search("private-test-body").notes, &(&1.id == critical.id))
  end
end
