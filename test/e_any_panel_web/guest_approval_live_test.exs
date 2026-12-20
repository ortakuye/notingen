defmodule EAnyPanelWeb.GuestApprovalLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, Capabilities, GuestApprovals, Hub}

  test "guest can open a share link without login and sign with PIN", %{conn: conn} do
    user =
      Accounts.create_user!(%{
        email: "glive#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    Capabilities.enable(user.id, "guest_approvals")

    {:ok, note} =
      Hub.save(user.id, nil, %{
        kind: "note",
        title: "Onay notu",
        body: "Metin",
        status: "open",
        minutes: 0
      })

    {:ok, _share, token} =
      GuestApprovals.create_share(user.id, note.id, %{"include_body" => true})

    {:ok, view, html} = live(conn, ~p"/g/#{token}")
    assert has_element?(view, "#guest-approval-page")
    assert has_element?(view, "#guest-approval-title", "Onay notu")
    refute html =~ "phoenixframework.org"
    refute html =~ "Get Started"
    assert has_element?(view, "#guest-signature-canvas")
    assert has_element?(view, "#guest-document-upload")

    view
    |> form("#guest-pin-form", guest: %{signer_name: "Zeynep"})
    |> render_submit()

    assert has_element?(view, "#guest-approval-signed")
  end
end
