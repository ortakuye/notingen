defmodule EAnyPanel.MessagingTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Messaging}

  defp user!(prefix) do
    Accounts.create_user!(%{
      email: "#{prefix}#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "direct chat send is optimistic-friendly with client_id under 100ms lab" do
    a = user!("a")
    b = user!("b")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)

    t0 = System.system_time(:millisecond)
    {:ok, msg, payload} = Messaging.send_message(a.id, conv.id, "merhaba", client_id: "c-1")
    elapsed = System.system_time(:millisecond) - t0

    assert msg.body == "merhaba"
    assert payload.client_id == "c-1"
    assert elapsed < 100
    assert Enum.any?(Messaging.list_messages(b.id, conv.id), &(&1.id == msg.id))
  end

  test "read receipts expose peer last_read_at and seen?" do
    a = user!("ra")
    b = user!("rb")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)
    {:ok, msg, _} = Messaging.send_message(a.id, conv.id, "görüldü mü?", client_id: "c-seen")

    refute Messaging.message_seen?(msg, Messaging.peer_last_read_at(conv, a.id))

    Messaging.mark_read(b.id, conv.id)
    refreshed = Messaging.get_conversation!(a.id, conv.id)
    peer_read = Messaging.peer_last_read_at(refreshed, a.id)

    assert %DateTime{} = peer_read
    assert Messaging.message_seen?(msg, peer_read)
  end

  test "old messages are preserved when new ones arrive" do
    a = user!("oa")
    b = user!("ob")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)
    {:ok, first, _} = Messaging.send_message(a.id, conv.id, "eski")
    {:ok, second, _} = Messaging.send_message(b.id, conv.id, "yeni")

    ids = Messaging.list_messages(a.id, conv.id) |> Enum.map(& &1.id)
    assert first.id in ids
    assert second.id in ids
  end
end
