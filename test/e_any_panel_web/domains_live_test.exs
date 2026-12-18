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

  test "lists domains and opens the card", %{conn: conn} do
    user = admin!()

    {:ok, domain} =
      Domains.create(user.id, %{
        "name" => "card.test",
        "registrar" => "ExampleReg",
        "expires_on" => ~D[2027-05-13]
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/domainler")

    assert has_element?(view, "#domains-home")
    assert has_element?(view, "#domain-card-#{domain.id}")
    assert has_element?(view, "#more-domains")
    assert has_element?(view, "#new-domain-form")

    {:ok, card, _} = live(conn, ~p"/admin/notingen/domainler/#{domain.id}")
    assert has_element?(card, "#domain-detail-#{domain.id}")
    assert has_element?(card, "#domain-access")
    assert has_element?(card, "#domain-password-mask")
    assert has_element?(card, "#domain-open-vault")
    assert has_element?(card, "#domain-dns-fetch")
    assert has_element?(card, "#domain-edit-form")
  end

  test "import preview requires confirmation", %{conn: conn} do
    user = admin!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/domainler/ice-aktar")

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
