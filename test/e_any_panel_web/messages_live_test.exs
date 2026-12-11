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
end
