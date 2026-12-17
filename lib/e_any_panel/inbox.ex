defmodule EAnyPanel.Inbox do
  @moduledoc """
  Unified inbound surface for NOTINGEN: unread messages + pending vault approvals.

  This is the "not gelsin" side of the capture → inbound → edit → approve → send loop.
  """

  alias EAnyPanel.{Messaging, VaultRequests}

  @doc """
  Compact summary for chrome badges and the Notlar inbox strip.
  """
  def summary(user_id) when is_integer(user_id) do
    conversations =
      user_id
      |> Messaging.list_conversations()
      |> Enum.filter(fn c -> Map.get(c, :unread_count, 0) > 0 end)
      |> Enum.take(8)

    pending = VaultRequests.list_pending(user_id)
    unread_messages = Messaging.unread_total(user_id)
    pending_approvals = length(pending)

    %{
      unread_messages: unread_messages,
      pending_approvals: pending_approvals,
      badge: unread_messages + pending_approvals,
      conversations: conversations,
      approvals: Enum.take(pending, 8)
    }
  end

  def summary(_), do: empty()

  def empty do
    %{
      unread_messages: 0,
      pending_approvals: 0,
      badge: 0,
      conversations: [],
      approvals: []
    }
  end
end
