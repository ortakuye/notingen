defmodule EAnyPanel.Messaging do
  @moduledoc """
  WhatsApp-simple / Discord-fast messaging over PubSub.
  Optimistic client_id round-trip; presence tracked in Presence.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Messaging.{Conversation, Member, Message}
  alias EAnyPanel.Accounts.User

  @topic_prefix "msg:conv:"

  def topic(conversation_id), do: @topic_prefix <> to_string(conversation_id)
  def user_topic(user_id), do: "msg:user:" <> to_string(user_id)

  def list_conversations(user_id) do
    Repo.all(
      from c in Conversation,
        join: m in Member,
        on: m.conversation_id == c.id,
        where: m.user_id == ^user_id,
        order_by: [desc: c.updated_at],
        preload: [members: :user]
    )
    |> Enum.map(&with_preview(&1, user_id))
  end

  def get_conversation!(user_id, id) do
    conversation =
      Repo.one!(
        from c in Conversation,
          join: m in Member,
          on: m.conversation_id == c.id,
          where: c.id == ^id and m.user_id == ^user_id,
          preload: [members: :user]
      )

    with_preview(conversation, user_id)
  end

  def ensure_direct(user_id, peer_user_id) when user_id != peer_user_id do
    case find_direct(user_id, peer_user_id) do
      %Conversation{} = c ->
        {:ok, get_conversation!(user_id, c.id)}

      nil ->
        Repo.transaction(fn ->
          {:ok, conv} =
            %Conversation{}
            |> Conversation.changeset(%{kind: "direct", created_by_id: user_id})
            |> Repo.insert()

          now = DateTime.utc_now() |> DateTime.truncate(:second)

          Enum.each([user_id, peer_user_id], fn uid ->
            %Member{}
            |> Member.changeset(%{
              conversation_id: conv.id,
              user_id: uid,
              joined_at: now
            })
            |> Repo.insert!()
          end)

          get_conversation!(user_id, conv.id)
        end)
    end
  end

  @doc "Create or reuse a small group chat for multi-person approvals."
  def ensure_group(owner_id, peer_ids, title) when is_list(peer_ids) do
    member_ids = Enum.uniq([owner_id | peer_ids])
    title = String.slice(to_string(title || "Onay"), 0, 80)

    Repo.transaction(fn ->
      {:ok, conv} =
        %Conversation{}
        |> Conversation.changeset(%{
          kind: "group",
          title: title,
          created_by_id: owner_id
        })
        |> Repo.insert()

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      Enum.each(member_ids, fn uid ->
        %Member{}
        |> Member.changeset(%{
          conversation_id: conv.id,
          user_id: uid,
          joined_at: now
        })
        |> Repo.insert!()
      end)

      conv.id
    end)
  end

  @doc """
  System-style card message (approval etc.). Body must never contain secrets.
  """
  def send_card_message(user_id, conversation_id, attrs) when is_map(attrs) do
    body = String.trim(to_string(attrs[:body] || attrs["body"] || ""))
    attachment_type = attrs[:attachment_type] || attrs["attachment_type"]
    attachment_id = attrs[:attachment_id] || attrs["attachment_id"]

    _ = get_conversation!(user_id, conversation_id)

    %Message{}
    |> Message.changeset(%{
      conversation_id: conversation_id,
      user_id: user_id,
      body: body,
      attachment_type: attachment_type && to_string(attachment_type),
      attachment_id: attachment_id && parse_int(attachment_id)
    })
    |> Repo.insert()
    |> case do
      {:ok, message} ->
        message = Repo.preload(message, :user)

        Conversation
        |> Repo.get!(conversation_id)
        |> Ecto.Changeset.change(%{updated_at: DateTime.utc_now() |> DateTime.truncate(:second)})
        |> Repo.update()

        payload = %{
          message: message_json(message),
          client_id: nil,
          sent_at_ms: System.system_time(:millisecond)
        }

        Phoenix.PubSub.broadcast(
          EAnyPanel.PubSub,
          topic(conversation_id),
          {:new_message, payload}
        )

        broadcast_inbox(conversation_id, payload)
        {:ok, message, payload}

      error ->
        error
    end
  end

  def list_messages(user_id, conversation_id, opts \\ []) do
    _ = get_conversation!(user_id, conversation_id)
    limit = Keyword.get(opts, :limit, 50)
    before_id = Keyword.get(opts, :before_id)

    q =
      from msg in Message,
        where: msg.conversation_id == ^conversation_id,
        order_by: [desc: msg.id],
        limit: ^limit,
        preload: [:user]

    q =
      if before_id do
        from msg in q, where: msg.id < ^before_id
      else
        q
      end

    q |> Repo.all() |> Enum.reverse()
  end

  def send_message(user_id, conversation_id, body, opts \\ []) do
    _ = get_conversation!(user_id, conversation_id)
    client_id = Keyword.get(opts, :client_id)

    %Message{}
    |> Message.changeset(%{
      conversation_id: conversation_id,
      user_id: user_id,
      body: String.trim(to_string(body || ""))
    })
    |> Repo.insert()
    |> case do
      {:ok, message} ->
        message = Repo.preload(message, :user)
        message = %{message | client_id: client_id}

        Conversation
        |> Repo.get!(conversation_id)
        |> Ecto.Changeset.change(%{updated_at: DateTime.utc_now() |> DateTime.truncate(:second)})
        |> Repo.update()

        payload = %{
          message: message_json(message),
          client_id: client_id,
          sent_at_ms: System.system_time(:millisecond)
        }

        Phoenix.PubSub.broadcast(
          EAnyPanel.PubSub,
          topic(conversation_id),
          {:new_message, payload}
        )

        broadcast_inbox(conversation_id, payload)

        {:ok, message, payload}

      error ->
        error
    end
  end

  def mark_read(user_id, conversation_id) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    from(m in Member,
      where: m.conversation_id == ^conversation_id and m.user_id == ^user_id
    )
    |> Repo.update_all(set: [last_read_at: now, updated_at: now])

    Phoenix.PubSub.broadcast(
      EAnyPanel.PubSub,
      topic(conversation_id),
      {:read_receipt, %{user_id: user_id, last_read_at: now, conversation_id: conversation_id}}
    )

    broadcast_inbox(conversation_id, %{kind: :read, user_id: user_id})

    :ok
  end

  @doc """
  Peer's last_read_at for direct chats — drives WhatsApp-style seen ticks.
  """
  def peer_last_read_at(conversation, user_id) do
    conversation.members
    |> Enum.reject(&(&1.user_id == user_id))
    |> Enum.map(& &1.last_read_at)
    |> Enum.reject(&is_nil/1)
    |> Enum.max(DateTime, fn -> nil end)
  end

  def message_seen?(%{inserted_at: %DateTime{} = at}, %DateTime{} = peer_read) do
    DateTime.compare(at, peer_read) != :gt
  end

  def message_seen?(_, _), do: false

  def unread_total(user_id) do
    conversations = list_conversations(user_id)

    Enum.reduce(conversations, 0, fn c, acc ->
      acc + Map.get(c, :unread_count, 0)
    end)
  end

  def searchable_peers(user_id, query) do
    term = "%" <> String.downcase(String.trim(query || "")) <> "%"

    Repo.all(
      from u in User,
        where: u.id != ^user_id and ilike(u.email, ^term),
        order_by: u.email,
        limit: 20
    )
  end

  def message_json(%Message{} = m) do
    %{
      id: m.id,
      conversation_id: m.conversation_id,
      user_id: m.user_id,
      body: m.body,
      client_id: m.client_id,
      inserted_at: m.inserted_at,
      user_email: m.user && m.user.email,
      attachment_type: m.attachment_type,
      attachment_id: m.attachment_id,
      pending: false
    }
  end

  defp parse_int(id) when is_integer(id), do: id

  defp parse_int(id) do
    case Integer.parse(to_string(id)) do
      {i, ""} -> i
      _ -> nil
    end
  end

  defp find_direct(user_id, peer_id) do
    Repo.one(
      from c in Conversation,
        where: c.kind == "direct",
        join: m1 in Member,
        on: m1.conversation_id == c.id and m1.user_id == ^user_id,
        join: m2 in Member,
        on: m2.conversation_id == c.id and m2.user_id == ^peer_id,
        limit: 1
    )
  end

  defp with_preview(%Conversation{} = c, user_id) do
    last =
      Repo.one(
        from m in Message,
          where: m.conversation_id == ^c.id,
          order_by: [desc: m.id],
          limit: 1,
          preload: [:user]
      )

    member = Enum.find(c.members, &(&1.user_id == user_id))
    last_read = member && member.last_read_at

    unread =
      case {last, last_read} do
        {nil, _} ->
          0

        {%{user_id: ^user_id}, _} ->
          0

        {%{inserted_at: at}, nil} ->
          if at, do: 1, else: 0

        {%{inserted_at: at, id: id}, read_at} ->
          if DateTime.compare(at, read_at) == :gt do
            Repo.one(
              from m in Message,
                where:
                  m.conversation_id == ^c.id and m.user_id != ^user_id and
                    m.inserted_at > ^read_at,
                select: count(m.id)
            ) || 0
          else
            _ = id
            0
          end
      end

    peer =
      c.members
      |> Enum.map(& &1.user)
      |> Enum.reject(&is_nil/1)
      |> Enum.find(&(&1.id != user_id))

    title =
      cond do
        c.kind == "group" and is_binary(c.title) and c.title != "" -> c.title
        peer -> peer.email
        true -> "Sohbet"
      end

    Map.merge(c, %{
      last_message: last,
      unread_count: unread,
      title_display: title,
      peer: peer
    })
  end

  defp broadcast_inbox(conversation_id, payload) do
    members =
      Repo.all(from m in Member, where: m.conversation_id == ^conversation_id, select: m.user_id)

    Enum.each(members, fn uid ->
      Phoenix.PubSub.broadcast(EAnyPanel.PubSub, user_topic(uid), {:inbox_update, payload})
    end)
  end
end
