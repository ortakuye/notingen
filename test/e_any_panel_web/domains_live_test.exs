defmodule EAnyPanelWeb.DomainsLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Domains}

  defp admin! do
    Accounts.create_user!(%{
      email: "domui#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "legacy domain routes redirect into notes", %{conn: conn} do
    user = admin!()

    {:ok, domain} =
      Domains.create(user.id, %{
        "name" => "card.test",
        "registrar" => "ExampleReg",
        "expires_on" => ~D[2027-05-13]
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    conn = get(conn, ~p"/admin/notingen/domainler")
    assert redirected_to(conn) == ~p"/admin/notingen?view=domains"

    conn = get(recycle(conn), ~p"/admin/notingen/domainler/#{domain.id}")
    assert redirected_to(conn) == ~p"/admin/notingen/n/#{domain.note_id}"

    conn = get(recycle(conn), ~p"/admin/notingen/domainler/ice-aktar")
    target = URI.parse(redirected_to(conn))
    assert target.path == "/admin/notingen"
    assert URI.decode_query(target.query) == %{"ice" => "1", "view" => "domains"}
  end

  test "domains live as notes: filter, card, vault mask", %{conn: conn} do
    user = admin!()

    {:ok, domain} =
      Domains.create(user.id, %{
        "name" => "card.test",
        "registrar" => "ExampleReg",
        "expires_on" => ~D[2027-05-13]
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen?view=domains")

    assert has_element?(view, "#domains-home")
    assert has_element?(view, "#view-domains")
    assert has_element?(view, "#domain-card-#{domain.id}")
    assert has_element?(view, "#domain-attention")
    assert has_element?(view, "#domain-filter-unknown")
    assert has_element?(view, "#domain-card-registrar-#{domain.id}", "ExampleReg")
    assert has_element?(view, "#domain-card-account-#{domain.id}", "Hesap bilinmiyor")
    assert has_element?(view, "#domain-card-expiry-#{domain.id}", "13.05.2027")
    refute has_element?(view, "#more-domains")
    assert has_element?(view, "#new-domain-form")

    {:ok, card, _} = live(conn, ~p"/admin/notingen/n/#{domain.note_id}")
    assert has_element?(card, "#note-editor-page")
    assert has_element?(card, "#domain-detail-#{domain.id}")
    assert has_element?(card, "#domain-access")
    assert has_element?(card, "#domain-password-mask")
    assert has_element?(card, "#domain-open-vault")
    assert has_element?(card, "#domain-dns-fetch")
    assert has_element?(card, "#domain-edit-form")
    assert has_element?(card, "#domain-note-banner")
    assert has_element?(card, "#domain-note-summary")
    assert has_element?(card, "#domain-account-summary", "Hesap bilinmiyor")
    assert has_element?(card, "#domain-registrar", "ExampleReg")
    assert has_element?(card, "#note-title-input")
  end

  test "saving contact email does not create a login account", %{conn: conn} do
    user = admin!()
    {:ok, domain} = Domains.create(user.id, %{"name" => "edit-contact.test"})
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, card, _} = live(conn, ~p"/admin/notingen/n/#{domain.note_id}")

    card
    |> form("#domain-edit-form",
      domain: %{
        name: "edit-contact.test",
        registrar: "ExampleReg",
        contact_email: "owner@example.test",
        registrar_source: "email",
        expires_source: "whois"
      }
    )
    |> render_submit()

    saved = Domains.get(user.id, domain.id)
    assert saved.contact_email == "owner@example.test"
    assert saved.registrar == "ExampleReg"
    assert saved.provider_account_id == nil
    assert Domains.list_accounts(user.id) == []
  end

  test "import preview requires confirmation", %{conn: conn} do
    user = admin!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen?view=domains&ice=1")

    view
    |> form("#domain-import-form",
      inventory: %{text: "domain,registrar\nfresh-import.test,ExampleReg"}
    )
    |> render_submit()

    assert has_element?(view, "#domain-import-preview")
    assert has_element?(view, "#import-row-fresh-import-test")
    assert Domains.list(user.id) == []

    view |> element("#domain-import-confirm") |> render_click()
    assert [%{name: "fresh-import.test"}] = Domains.list(user.id)
  end
end
