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

  test "direct chat send is optimistic-friendly with client_id" do
    a = user!("a")
    b = user!("b")
    {:ok, conv} = Messaging.ensure_direct(a.id, b.id)

    t0 = System.system_time(:millisecond)
    {:ok, msg, payload} = Messaging.send_message(a.id, conv.id, "merhaba", client_id: "c-1")
    elapsed = System.system_time(:millisecond) - t0

    assert msg.body == "merhaba"
    assert payload.client_id == "c-1"
    assert elapsed < 500
    assert Enum.any?(Messaging.list_messages(b.id, conv.id), &(&1.id == msg.id))
  end
end
