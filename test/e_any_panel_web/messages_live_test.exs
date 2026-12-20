defmodule EAnyPanelWeb.MessagesLiveTest do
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

  test "inbox and thread UI with send + receipt ticks", %{conn: conn} do
    a = user!("lv-a")
    b = user!("lv-b")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)

    conn = Plug.Test.init_test_session(conn, %{user_id: a.id})
    {:ok, view, _html} = live(conn, ~p"/admin/messages")

    assert has_element?(view, "#messages-home")
    assert has_element?(view, "#conversation-list")

    {:ok, view, _html} = live(conn, ~p"/admin/messages/#{conv.id}")
    assert has_element?(view, "#chat-thread")
    assert has_element?(view, "#chat-composer")
    assert has_element?(view, "#chat-messages")

    view
    |> form("#chat-composer", %{body: "selam N3"})
    |> render_submit()

    html = render(view)
    assert html =~ "selam N3"

    Messaging.mark_read(b.id, conv.id)
    send(view.pid, {:read_receipt, %{user_id: b.id, last_read_at: DateTime.utc_now()}})
    assert render(view) =~ "✓✓"
  end

  test "thread renders interactive n-of-m approval card", %{conn: conn} do
    owner = user!("appr-owner")
    peer = user!("appr-peer")

    {:ok, _} =
      EAnyPanel.PersonalPasswords.create(owner.id, %{
        "title" => "Mail",
        "password" => "THREAD-SECRET",
        "username" => "a@b.c"
      })

    {:ok, req} =
      EAnyPanel.VaultRequests.create(
        owner.id,
        %{
          "item" => "Mail",
          "purpose" => "thread card",
          "scope" => "use",
          "approver_ids" => [peer.id],
          "required_approvals" => 2
        },
        %{"agent_name" => "mcp-agent"}
      )

    conn = Plug.Test.init_test_session(conn, %{user_id: owner.id})
    {:ok, view, html} = live(conn, ~p"/admin/messages/#{req.conversation_id}")
    refute html =~ "THREAD-SECRET"
    assert has_element?(view, "[id^=msg-approval-card-]")
    assert render(view) =~ "0 / 2"

    card_id =
      EAnyPanel.Messaging.list_messages(owner.id, req.conversation_id)
      |> Enum.find(&(&1.attachment_type == "vault_request"))
      |> Map.fetch!(:id)

    view
    |> element("#msg-approval-card-#{card_id}-pin-form")
    |> render_change(%{"request_id" => "#{req.id}", "pin" => "2468"})

    html = view |> element("#msg-approval-card-#{card_id}-approve") |> render_click()
    refute html =~ "THREAD-SECRET"
    assert html =~ "1 / 2"
    assert html =~ "onayladı"
  end

  test "inbox shows search, spaces panel and pin controls", %{conn: conn} do
    a = user!("lv-pin")
    b = user!("lv-pinb")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)
    {:ok, _, _} = Messaging.send_message(a.id, conv.id, "selam")

    conn = Plug.Test.init_test_session(conn, %{user_id: a.id})
    {:ok, view, _} = live(conn, ~p"/admin/messages")

    assert has_element?(view, "#inbox-search")
    assert has_element?(view, "#messages-new")
    assert has_element?(view, "#conversation-list")
    refute has_element?(view, "#spaces-panel")
    refute has_element?(view, "#peer-search")
    assert has_element?(view, "#conv-#{conv.id}")
    assert has_element?(view, "#pin-conv-#{conv.id}")
    assert has_element?(view, "#mute-conv-#{conv.id}")

    view |> element("#messages-new") |> render_click()
    assert has_element?(view, "#messages-new-sheet")
    assert has_element?(view, "#spaces-panel")
    assert has_element?(view, "#peer-search")
  end
end
