defmodule EAnyPanel.Messaging do
  @moduledoc """
  WhatsApp / Telegram / Discord-lite messaging over PubSub.

  Optimistic client_id round-trip; presence + last seen; reactions; reply;
  edit/delete-for-everyone; pin/mute; spaces with channels.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.LinkPreview

  alias EAnyPanel.Messaging.{
    Conversation,
    Member,
    Message,
    Reaction,
    Space,
    SpaceMember,
    PresenceState
  }

  alias EAnyPanel.Accounts.User

  @topic_prefix "msg:conv:"
  @allowed_emojis ~w(👍 ❤️ 😂 😮 😢 🔥 ✅)

  def topic(conversation_id), do: @topic_prefix <> to_string(conversation_id)
  def user_topic(user_id), do: "msg:user:" <> to_string(user_id)

  def allowed_emojis, do: @allowed_emojis

  def list_conversations(user_id) do
    Repo.all(
      from c in Conversation,
        join: m in Member,
        on: m.conversation_id == c.id,
        where: m.user_id == ^user_id,
        order_by: [desc: m.pinned, desc: c.updated_at],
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
              joined_at: now,
              role: if(uid == user_id, do: "owner", else: "member")
            })
            |> Repo.insert!()
          end)

          get_conversation!(user_id, conv.id)
        end)
    end
  end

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
          joined_at: now,
          role: if(uid == owner_id, do: "owner", else: "member")
        })
        |> Repo.insert!()
      end)

      conv.id
    end)
  end

  def create_group(owner_id, peer_ids, title) when is_list(peer_ids) do
    case ensure_group(owner_id, peer_ids, title) do
      {:ok, id} -> {:ok, get_conversation!(owner_id, id)}
      error -> error
    end
  end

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
    |> finalize_send(conversation_id, nil)
  end

  def list_messages(user_id, conversation_id, opts \\ []) do
    _ = get_conversation!(user_id, conversation_id)
    limit = Keyword.get(opts, :limit, 50)
    before_id = Keyword.get(opts, :before_id)

    q =
      from msg in Message,
        where: msg.conversation_id == ^conversation_id and is_nil(msg.deleted_at),
        order_by: [desc: msg.id],
        limit: ^limit,
        preload: [:user, :reply_to, reactions: :user]

    q =
      if before_id do
        from msg in q, where: msg.id < ^before_id
      else
        q
      end

    q |> Repo.all() |> Enum.reverse() |> Enum.map(&decorate_message/1)
  end

  def send_message(user_id, conversation_id, body, opts \\ []) do
    _ = get_conversation!(user_id, conversation_id)
    client_id = Keyword.get(opts, :client_id)
    reply_to_id = Keyword.get(opts, :reply_to_id)
    media_kind = Keyword.get(opts, :media_kind)
    media_url = Keyword.get(opts, :media_url)
    media_thumb_url = Keyword.get(opts, :media_thumb_url)
    media_meta = Keyword.get(opts, :media_meta, %{})

    body = String.trim(to_string(body || ""))

    if secret_blocked?(body) do
      {:error, :password_not_shareable}
    else
      attrs = %{
        conversation_id: conversation_id,
        user_id: user_id,
        body: if(body == "" and media_kind, do: " ", else: body),
        reply_to_id: reply_to_id,
        media_kind: media_kind,
        media_url: media_url,
        media_thumb_url: media_thumb_url,
        media_meta: media_meta || %{}
      }

      attrs =
        if media_kind == "link" and is_binary(media_url) do
          preview = LinkPreview.card(media_url)
          Map.put(attrs, :media_meta, Map.merge(media_meta || %{}, stringify_keys(preview)))
        else
          attrs
        end

      %Message{}
      |> Message.changeset(attrs)
      |> Repo.insert()
      |> finalize_send(conversation_id, client_id)
    end
  end

  def edit_message(user_id, message_id, body) do
    body = String.trim(to_string(body || ""))

    with %Message{} = msg <- Repo.get(Message, message_id),
         true <- msg.user_id == user_id,
         true <- is_nil(msg.deleted_at),
         false <- secret_blocked?(body),
         {:ok, updated} <-
           msg
           |> Message.changeset(%{
             body: body,
             edited_at: DateTime.utc_now() |> DateTime.truncate(:second)
           })
           |> Repo.update() do
      updated = decorate_message(Repo.preload(updated, [:user, :reply_to, reactions: :user]))
      broadcast_message_event(updated.conversation_id, {:message_updated, message_json(updated)})
      {:ok, updated}
    else
      _ -> {:error, :forbidden}
    end
  end

  def delete_message(user_id, message_id) do
    with %Message{} = msg <- Repo.get(Message, message_id),
         true <- msg.user_id == user_id,
         {:ok, updated} <-
           msg
           |> Message.changeset(%{
             deleted_at: DateTime.utc_now() |> DateTime.truncate(:second),
             body: ""
           })
           |> Repo.update() do
      broadcast_message_event(updated.conversation_id, {:message_deleted, %{id: updated.id}})
      {:ok, updated}
    else
      _ -> {:error, :forbidden}
    end
  end

  def forward_message(user_id, message_id, target_conversation_id) do
    src = Message |> Repo.get(message_id) |> Repo.preload(:user)

    with %Message{} = src <- src,
         true <- member?(user_id, src.conversation_id),
         _ <- get_conversation!(user_id, target_conversation_id),
         {:ok, message, payload} <-
           send_message(user_id, target_conversation_id, src.body,
             media_kind: src.media_kind,
             media_url: src.media_url,
             media_thumb_url: src.media_thumb_url,
             media_meta: Map.put(src.media_meta || %{}, "forwarded", true)
           ) do
      {:ok, message} =
        message
        |> Message.changeset(%{forwarded_from_id: src.id})
        |> Repo.update()

      {:ok, decorate_message(Repo.preload(message, [:user, :reply_to, reactions: :user])),
       payload}
    else
      {:error, _} = error -> error
      _ -> {:error, :forbidden}
    end
  end

  def toggle_reaction(user_id, message_id, emoji) when emoji in @allowed_emojis do
    with %Message{} = msg <- Repo.get(Message, message_id),
         true <- member?(user_id, msg.conversation_id),
         true <- is_nil(msg.deleted_at) do
      case Repo.get_by(Reaction, message_id: message_id, user_id: user_id, emoji: emoji) do
        nil ->
          %Reaction{}
          |> Reaction.changeset(%{message_id: message_id, user_id: user_id, emoji: emoji})
          |> Repo.insert!()

        existing ->
          Repo.delete!(existing)
      end

      refreshed =
        Message
        |> Repo.get!(message_id)
        |> Repo.preload([:user, :reply_to, reactions: :user])
        |> decorate_message()

      broadcast_message_event(
        refreshed.conversation_id,
        {:message_updated, message_json(refreshed)}
      )

      {:ok, refreshed}
    else
      _ -> {:error, :forbidden}
    end
  end

  def toggle_reaction(_, _, _), do: {:error, :invalid_emoji}

  def set_pin(user_id, conversation_id, pinned?) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    {count, _} =
      from(m in Member,
        where: m.conversation_id == ^conversation_id and m.user_id == ^user_id
      )
      |> Repo.update_all(set: [pinned: !!pinned?, updated_at: now])

    if count == 1, do: :ok, else: {:error, :forbidden}
  end

  def set_mute(user_id, conversation_id, muted?) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    {count, _} =
      from(m in Member,
        where: m.conversation_id == ^conversation_id and m.user_id == ^user_id
      )
      |> Repo.update_all(set: [muted: !!muted?, updated_at: now])

    if count == 1, do: :ok, else: {:error, :forbidden}
  end

  def touch_presence(user_id) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case Repo.get_by(PresenceState, user_id: user_id) do
      nil ->
        %PresenceState{}
        |> PresenceState.changeset(%{user_id: user_id, last_seen_at: now})
        |> Repo.insert()

      state ->
        state
        |> PresenceState.changeset(%{last_seen_at: now})
        |> Repo.update()
    end

    :ok
  end

  def last_seen(user_id) do
    case Repo.get_by(PresenceState, user_id: user_id) do
      %{last_seen_at: at} -> at
      _ -> nil
    end
  end

  def create_space(owner_id, name) do
    slug =
      name
      |> to_string()
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/u, "-")
      |> String.trim("-")
      |> then(fn s -> if s == "", do: "space", else: s end)
      |> then(&(&1 <> "-" <> Integer.to_string(System.unique_integer([:positive]))))

    token = Base.url_encode64(:crypto.strong_rand_bytes(18), padding: false)

    Repo.transaction(fn ->
      {:ok, space} =
        %Space{}
        |> Space.changeset(%{
          name: String.slice(to_string(name), 0, 80),
          slug: slug,
          owner_id: owner_id,
          invite_token: token,
          private: true
        })
        |> Repo.insert()

      %SpaceMember{}
      |> SpaceMember.changeset(%{space_id: space.id, user_id: owner_id, role: "owner"})
      |> Repo.insert!()

      {:ok, general} =
        %Conversation{}
        |> Conversation.changeset(%{
          kind: "channel",
          title: "genel",
          channel_slug: "genel",
          space_id: space.id,
          created_by_id: owner_id
        })
        |> Repo.insert()

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      %Member{}
      |> Member.changeset(%{
        conversation_id: general.id,
        user_id: owner_id,
        joined_at: now,
        role: "owner"
      })
      |> Repo.insert!()

      %{space: space, channel: get_conversation!(owner_id, general.id)}
    end)
  end

  def list_spaces(user_id) do
    Repo.all(
      from s in Space,
        join: m in SpaceMember,
        on: m.space_id == s.id,
        where: m.user_id == ^user_id,
        order_by: [asc: s.name],
        preload: [:channels]
    )
  end

  def join_space_by_invite(user_id, token) do
    with %Space{} = space <- Repo.get_by(Space, invite_token: token),
         nil <- Repo.get_by(SpaceMember, space_id: space.id, user_id: user_id) do
      Repo.transaction(fn ->
        %SpaceMember{}
        |> SpaceMember.changeset(%{space_id: space.id, user_id: user_id, role: "member"})
        |> Repo.insert!()

        channels = Repo.all(from c in Conversation, where: c.space_id == ^space.id)
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        Enum.each(channels, fn ch ->
          %Member{}
          |> Member.changeset(%{
            conversation_id: ch.id,
            user_id: user_id,
            joined_at: now,
            role: "member"
          })
          |> Repo.insert!(
            on_conflict: :nothing,
            conflict_target: [:conversation_id, :user_id]
          )
        end)

        space
      end)
    else
      %SpaceMember{} -> {:ok, :already_member}
      nil -> {:error, :not_found}
    end
  end

  def mark_read(user_id, conversation_id) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    from(m in Member,
      where: m.conversation_id == ^conversation_id and m.user_id == ^user_id
    )
    |> Repo.update_all(set: [last_read_at: now, last_seen_at: now, updated_at: now])

    touch_presence(user_id)

    Phoenix.PubSub.broadcast(
      EAnyPanel.PubSub,
      topic(conversation_id),
      {:read_receipt, %{user_id: user_id, last_read_at: now, conversation_id: conversation_id}}
    )

    broadcast_inbox(conversation_id, %{kind: :read, user_id: user_id})

    :ok
  end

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
      if Map.get(c, :muted), do: acc, else: acc + Map.get(c, :unread_count, 0)
    end)
  end

  def searchable_peers(user_id, query) do
    term = "%" <> String.downcase(String.trim(query || "")) <> "%"

    Repo.all(
      from u in User,
        where:
          u.id != ^user_id and
            (ilike(u.email, ^term) or ilike(coalesce(u.username, ""), ^term)),
        order_by: [asc: u.username, asc: u.email],
        limit: 20
    )
  end

  def search_conversations(user_id, query) do
    q = String.downcase(String.trim(query || ""))

    list_conversations(user_id)
    |> Enum.filter(fn c ->
      title = String.downcase(to_string(c.title_display || ""))
      preview = String.downcase(to_string((c.last_message && c.last_message.body) || ""))
      q == "" or String.contains?(title, q) or String.contains?(preview, q)
    end)
  end

  def message_json(%Message{} = m) do
    m = decorate_message(m)

    %{
      id: m.id,
      conversation_id: m.conversation_id,
      user_id: m.user_id,
      body: if(m.deleted_at, do: "", else: m.body),
      client_id: m.client_id,
      inserted_at: m.inserted_at,
      edited_at: m.edited_at,
      deleted_at: m.deleted_at,
      user_email: m.user && EAnyPanel.Accounts.display_label(m.user),
      attachment_type: m.attachment_type,
      attachment_id: m.attachment_id,
      reply_to_id: m.reply_to_id,
      reply_preview: m.reply_preview,
      media_kind: m.media_kind,
      media_url: m.media_url,
      media_thumb_url: m.media_thumb_url,
      media_meta: m.media_meta || %{},
      reactions: m.reaction_summary || [],
      pending: false,
      forwarded: m.forwarded_from_id != nil
    }
  end

  defp finalize_send({:ok, message}, conversation_id, client_id) do
    message =
      message
      |> Repo.preload([:user, :reply_to, reactions: :user])
      |> then(&%{&1 | client_id: client_id})
      |> decorate_message()

    Conversation
    |> Repo.get!(conversation_id)
    |> Ecto.Changeset.change(%{updated_at: DateTime.utc_now() |> DateTime.truncate(:second)})
    |> Repo.update()

    payload = %{
      message: message_json(message),
      client_id: client_id,
      sent_at_ms: System.system_time(:millisecond)
    }

    Phoenix.PubSub.broadcast(EAnyPanel.PubSub, topic(conversation_id), {:new_message, payload})
    broadcast_inbox(conversation_id, payload)
    {:ok, message, payload}
  end

  defp finalize_send(error, _, _), do: error

  defp broadcast_message_event(conversation_id, event) do
    Phoenix.PubSub.broadcast(EAnyPanel.PubSub, topic(conversation_id), event)
    broadcast_inbox(conversation_id, event)
  end

  defp decorate_message(%Message{} = m) do
    reply_preview =
      case m.reply_to do
        %Message{body: body, user: %EAnyPanel.Accounts.User{} = user} ->
          %{
            body: String.slice(body || "", 0, 80),
            user_email: EAnyPanel.Accounts.display_label(user)
          }

        %Message{body: body} ->
          %{body: String.slice(body || "", 0, 80), user_email: nil}

        _ ->
          nil
      end

    reaction_summary =
      (m.reactions || [])
      |> Enum.group_by(& &1.emoji)
      |> Enum.map(fn {emoji, list} ->
        %{emoji: emoji, count: length(list), user_ids: Enum.map(list, & &1.user_id)}
      end)

    Map.merge(m, %{reply_preview: reply_preview, reaction_summary: reaction_summary})
  end

  defp decorate_message(m), do: m

  defp member?(user_id, conversation_id) do
    !!Repo.get_by(Member, user_id: user_id, conversation_id: conversation_id)
  end

  defp secret_blocked?(body) when is_binary(body) do
    down = String.downcase(body)

    String.contains?(down, "password:") or String.contains?(down, "şifre:") or
      String.contains?(down, "sifre:")
  end

  defp secret_blocked?(_), do: false

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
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
          where: m.conversation_id == ^c.id and is_nil(m.deleted_at),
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

        {%{inserted_at: at}, read_at} ->
          if DateTime.compare(at, read_at) == :gt do
            Repo.one(
              from m in Message,
                where:
                  m.conversation_id == ^c.id and m.user_id != ^user_id and is_nil(m.deleted_at) and
                    m.inserted_at > ^read_at,
                select: count(m.id)
            ) || 0
          else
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
        c.kind in ["group", "channel"] and is_binary(c.title) and c.title != "" -> c.title
        peer -> peer.email
        true -> "Sohbet"
      end

    peer_last_seen = peer && last_seen(peer.id)

    Map.merge(c, %{
      last_message: last,
      unread_count: unread,
      title_display: title,
      peer: peer,
      pinned: member && member.pinned,
      muted: member && member.muted,
      avatar_initial: LinkPreview.initial_for_card(title),
      avatar_accent: LinkPreview.accent_for_card(title),
      peer_last_seen: peer_last_seen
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
