defmodule EAnyPanelWeb.MessagesLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Messaging, VaultRequests}
  alias EAnyPanel.VaultRequests.ApprovalPin
  alias EAnyPanelWeb.Presence

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, Messaging.user_topic(user.id))
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, "notingen:approvals:#{user.id}")
      Messaging.touch_presence(user.id)
    end

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: gettext("Messages"),
       conversation: nil,
       peers: [],
       peer_query: "",
       inbox_query: "",
       composer: "",
       presence: %{},
       last_latency_ms: nil,
       peer_last_read_at: nil,
       peer_typing?: false,
       pending: %{},
       reply_to: nil,
       action_msg: nil,
       edit_id: nil,
       edit_body: "",
       spaces: [],
       jump_unread?: false,
       browser_notify?: true,
       compose_open?: false,
       approval_cards: %{},
       approval_pins: %{},
       pin_configured?: ApprovalPin.configured?(user.id)
     )
     |> stream(:messages, [])
     |> refresh_inbox()
     |> refresh_spaces()}
  end

  def handle_params(%{"id" => id}, _uri, socket) do
    user_id = socket.assigns.current_user.id
    conversation = Messaging.get_conversation!(user_id, id)
    messages = Messaging.list_messages(user_id, conversation.id)
    peer_read = Messaging.peer_last_read_at(conversation, user_id)

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, Messaging.topic(conversation.id))
      Messaging.touch_presence(user_id)

      {:ok, _} =
        Presence.track(self(), Messaging.topic(conversation.id), user_id, %{
          email: socket.assigns.current_user.email,
          online_at: System.system_time(:second),
          typing: false
        })
    end

    Messaging.mark_read(user_id, conversation.id)

    {:noreply,
     socket
     |> assign(
       conversation: conversation,
       page_title: conversation.title_display,
       presence: presence_map(conversation.id),
       peer_last_read_at: peer_read,
       peer_typing?: false,
       reply_to: nil,
       action_msg: nil,
       edit_id: nil,
       jump_unread?: conversation.unread_count > 0,
       compose_open?: false,
       approval_cards: load_approval_cards(user_id, messages)
     )
     |> stream(:messages, messages, reset: true)
     |> refresh_inbox()}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply,
     assign(socket,
       conversation: nil,
       page_title: gettext("Messages"),
       peer_last_read_at: nil,
       peer_typing?: false,
       reply_to: nil,
       action_msg: nil
     )}
  end

  def handle_event("open_compose", _params, socket) do
    {:noreply, assign(socket, compose_open?: true)}
  end

  def handle_event("close_compose", _params, socket) do
    {:noreply, assign(socket, compose_open?: false, peers: [], peer_query: "")}
  end

  def handle_event("search_peers", %{"q" => q}, socket) do
    peers =
      if String.trim(q) == "" do
        []
      else
        Messaging.searchable_peers(socket.assigns.current_user.id, q)
      end

    {:noreply, assign(socket, peer_query: q, peers: peers)}
  end

  def handle_event("search_inbox", %{"q" => q}, socket) do
    conversations = Messaging.search_conversations(socket.assigns.current_user.id, q)
    unread = Enum.reduce(conversations, 0, &(&1.unread_count + &2))
    {:noreply, assign(socket, inbox_query: q, conversations: conversations, unread: unread)}
  end

  def handle_event("start_chat", %{"id" => peer_id}, socket) do
    {:ok, conv} =
      Messaging.ensure_direct(socket.assigns.current_user.id, String.to_integer(peer_id))

    {:noreply,
     socket |> assign(compose_open?: false) |> push_patch(to: ~p"/admin/messages/#{conv.id}")}
  end

  def handle_event("open", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/messages/#{id}")}
  end

  def handle_event("back", _, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/messages")}
  end

  def handle_event("approval_pin_change", params, socket) do
    id = parse_id(params["request_id"] || params["id"])
    pin = params["pin"] || ""

    pins =
      if id do
        Map.put(socket.assigns.approval_pins, id, pin)
      else
        socket.assigns.approval_pins
      end

    {:noreply, assign(socket, approval_pins: pins)}
  end

  def handle_event("approval_approve", %{"id" => id}, socket) do
    decide_approval(socket, id, :approve)
  end

  def handle_event("approval_deny", %{"id" => id}, socket) do
    decide_approval(socket, id, :deny)
  end

  def handle_event("composer", %{"body" => body}, socket) do
    socket = assign(socket, composer: body)
    socket = maybe_set_typing(socket, String.trim(to_string(body || "")) != "")
    {:noreply, socket}
  end

  def handle_event("typing_stop", _, socket) do
    {:noreply, maybe_set_typing(socket, false)}
  end

  def handle_event("send", params, socket) do
    body = params["body"] || socket.assigns.composer
    client_id = params["client_id"] || "c-" <> Integer.to_string(System.system_time(:microsecond))
    started = System.system_time(:millisecond)
    conv = socket.assigns.conversation
    reply_to = socket.assigns.reply_to

    if conv && String.trim(to_string(body || "")) != "" do
      optimistic = %{
        id: client_id,
        body: String.trim(body),
        user_id: socket.assigns.current_user.id,
        client_id: client_id,
        pending: true,
        user_email: socket.assigns.current_user.email,
        inserted_at: DateTime.utc_now(),
        reply_preview:
          reply_to && %{body: String.slice(reply_to.body || "", 0, 80), user_email: nil},
        reactions: []
      }

      send(
        self(),
        {:persist_message, conv.id, body, client_id, started, reply_to && reply_to.id}
      )

      {:noreply,
       socket
       |> maybe_set_typing(false)
       |> assign(
         composer: "",
         reply_to: nil,
         pending: Map.put(socket.assigns.pending, client_id, started)
       )
       |> stream_insert(:messages, optimistic)
       |> push_event("msg:clear_composer", %{})}
    else
      {:noreply, socket}
    end
  end

  def handle_event("retry_send", %{"client_id" => client_id, "body" => body}, socket) do
    conv = socket.assigns.conversation
    started = System.system_time(:millisecond)

    if conv do
      send(self(), {:persist_message, conv.id, body, client_id, started, nil})
      {:noreply, assign(socket, pending: Map.put(socket.assigns.pending, client_id, started))}
    else
      {:noreply, socket}
    end
  end

  def handle_event("load_older", %{"before_id" => before_id}, socket) do
    conv = socket.assigns.conversation

    older =
      Messaging.list_messages(socket.assigns.current_user.id, conv.id,
        before_id: String.to_integer(before_id),
        limit: 40
      )

    {:noreply,
     Enum.reduce(older, socket, fn msg, acc -> stream_insert(acc, :messages, msg, at: 0) end)}
  end

  def handle_event("reply", %{"id" => id}, socket) do
    msg = find_stream_message(socket, id)
    {:noreply, assign(socket, reply_to: msg, action_msg: nil)}
  end

  def handle_event("cancel_reply", _, socket), do: {:noreply, assign(socket, reply_to: nil)}

  def handle_event("open_actions", %{"id" => id}, socket) do
    {:noreply, assign(socket, action_msg: find_stream_message(socket, id))}
  end

  def handle_event("close_actions", _, socket), do: {:noreply, assign(socket, action_msg: nil)}

  def handle_event("react", %{"id" => id, "emoji" => emoji}, socket) do
    case Messaging.toggle_reaction(socket.assigns.current_user.id, parse_id(id), emoji) do
      {:ok, msg} ->
        {:noreply, socket |> assign(action_msg: nil) |> stream_insert(:messages, msg)}

      _ ->
        {:noreply, put_flash(socket, :error, "Tepki eklenemedi")}
    end
  end

  def handle_event("start_edit", %{"id" => id}, socket) do
    msg = find_stream_message(socket, id)

    if msg && msg.user_id == socket.assigns.current_user.id do
      {:noreply, assign(socket, edit_id: msg.id, edit_body: msg.body, action_msg: nil)}
    else
      {:noreply, socket}
    end
  end

  def handle_event("cancel_edit", _, socket),
    do: {:noreply, assign(socket, edit_id: nil, edit_body: "")}

  def handle_event("save_edit", %{"message_id" => id, "body" => body}, socket) do
    case Messaging.edit_message(socket.assigns.current_user.id, parse_id(id), body) do
      {:ok, msg} ->
        {:noreply,
         socket
         |> assign(edit_id: nil, edit_body: "")
         |> stream_insert(:messages, msg)}

      {:error, :password_not_shareable} ->
        {:noreply, put_flash(socket, :error, "Şifreler mesaja yazılamaz")}

      _ ->
        {:noreply, put_flash(socket, :error, "Düzenlenemedi")}
    end
  end

  def handle_event("delete_message", %{"id" => id}, socket) do
    case Messaging.delete_message(socket.assigns.current_user.id, parse_id(id)) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(action_msg: nil)
         |> stream_delete(:messages, %{id: parse_id(id)})}

      _ ->
        {:noreply, put_flash(socket, :error, "Silinemedi")}
    end
  end

  def handle_event("toggle_pin", %{"id" => id}, socket) do
    conv = Enum.find(socket.assigns.conversations, &(to_string(&1.id) == to_string(id)))
    pinned? = conv && !conv.pinned
    :ok = Messaging.set_pin(socket.assigns.current_user.id, parse_id(id), pinned?)
    {:noreply, refresh_inbox(socket)}
  end

  def handle_event("toggle_mute", %{"id" => id}, socket) do
    conv = Enum.find(socket.assigns.conversations, &(to_string(&1.id) == to_string(id)))
    muted? = conv && !conv.muted
    :ok = Messaging.set_mute(socket.assigns.current_user.id, parse_id(id), muted?)
    {:noreply, refresh_inbox(socket)}
  end

  def handle_event("create_group", %{"title" => title, "peer_ids" => peer_ids}, socket) do
    ids =
      peer_ids
      |> List.wrap()
      |> Enum.map(&parse_id/1)
      |> Enum.reject(&is_nil/1)

    case Messaging.create_group(socket.assigns.current_user.id, ids, title) do
      {:ok, conv} -> {:noreply, push_patch(socket, to: ~p"/admin/messages/#{conv.id}")}
      _ -> {:noreply, put_flash(socket, :error, "Grup açılamadı")}
    end
  end

  def handle_event("create_space", %{"name" => name}, socket) do
    case Messaging.create_space(socket.assigns.current_user.id, name) do
      {:ok, %{channel: ch}} ->
        {:noreply,
         socket
         |> assign(compose_open?: false)
         |> refresh_spaces()
         |> push_patch(to: ~p"/admin/messages/#{ch.id}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Alan açılamadı")}
    end
  end

  def handle_event("join_invite", %{"token" => token}, socket) do
    case Messaging.join_space_by_invite(socket.assigns.current_user.id, token) do
      {:ok, _} ->
        {:noreply,
         socket |> refresh_spaces() |> refresh_inbox() |> put_flash(:info, "Alana katıldınız")}

      _ ->
        {:noreply, put_flash(socket, :error, "Davet geçersiz")}
    end
  end

  def handle_event("jump_unread", _, socket) do
    {:noreply, socket |> assign(jump_unread?: false) |> push_event("msg:jump_unread", %{})}
  end

  def handle_event("attach_link", %{"url" => url}, socket) do
    conv = socket.assigns.conversation
    url = String.trim(to_string(url || ""))

    if conv && String.match?(url, ~r/^https?:\/\//i) do
      case Messaging.send_message(socket.assigns.current_user.id, conv.id, url,
             media_kind: "link",
             media_url: url
           ) do
        {:ok, msg, _} ->
          {:noreply, stream_insert(socket, :messages, msg)}

        {:error, :password_not_shareable} ->
          {:noreply, put_flash(socket, :error, "Şifreler paylaşılamaz")}

        _ ->
          {:noreply, put_flash(socket, :error, "Bağlantı gönderilemedi")}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info({:persist_message, conv_id, body, client_id, started, reply_to_id}, socket) do
    opts = [client_id: client_id, reply_to_id: reply_to_id]

    case Messaging.send_message(socket.assigns.current_user.id, conv_id, body, opts) do
      {:ok, message, _payload} ->
        latency = System.system_time(:millisecond) - started

        {:noreply,
         socket
         |> assign(
           last_latency_ms: latency,
           pending: Map.delete(socket.assigns.pending, client_id)
         )
         |> stream_delete(:messages, %{id: client_id})
         |> stream_insert(:messages, message)
         |> push_event("msg:latency", %{ms: latency, client_id: client_id})}

      {:error, :password_not_shareable} ->
        {:noreply,
         socket
         |> assign(pending: Map.delete(socket.assigns.pending, client_id))
         |> put_flash(:error, "Şifreler mesaja yazılamaz")
         |> stream_delete(:messages, %{id: client_id})}

      {:error, _} ->
        {:noreply,
         socket
         |> assign(pending: Map.delete(socket.assigns.pending, client_id))
         |> put_flash(:error, "Gönderilemedi — tekrar deneyin")
         |> push_event("msg:failed", %{client_id: client_id, body: body})}
    end
  end

  def handle_info({:new_message, payload}, socket) do
    message = normalize_message(payload[:message] || payload["message"])
    client_id = payload[:client_id] || payload["client_id"]
    me = socket.assigns.current_user.id

    socket =
      cond do
        client_id && Map.has_key?(socket.assigns.pending, client_id) ->
          socket

        message && message.user_id == me && client_id ->
          socket
          |> stream_delete(:messages, %{id: client_id})
          |> stream_insert(:messages, message)

        message && socket.assigns.conversation ->
          stream_insert(socket, :messages, message)

        true ->
          socket
      end

    if socket.assigns.conversation && message && message.user_id != me do
      Messaging.mark_read(me, socket.assigns.conversation.id)

      socket =
        if socket.assigns.browser_notify? do
          push_event(socket, "msg:notify", %{
            title: socket.assigns.conversation.title_display,
            body: String.slice(to_string(message.body || ""), 0, 80)
          })
        else
          socket
        end

      {:noreply, refresh_inbox(socket)}
    else
      {:noreply, refresh_inbox(socket)}
    end
  end

  def handle_info({:message_updated, payload}, socket) do
    message = normalize_message(payload)

    if message && socket.assigns.conversation do
      {:noreply, stream_insert(socket, :messages, message)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:message_deleted, %{id: id}}, socket) do
    if socket.assigns.conversation do
      {:noreply, stream_delete(socket, :messages, %{id: id})}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:read_receipt, payload}, socket) do
    peer_id = payload[:user_id] || payload["user_id"]
    read_at = payload[:last_read_at] || payload["last_read_at"]
    me = socket.assigns.current_user.id

    if peer_id && peer_id != me && socket.assigns.conversation do
      messages = Messaging.list_messages(me, socket.assigns.conversation.id)

      {:noreply,
       socket
       |> assign(peer_last_read_at: read_at)
       |> stream(:messages, messages, reset: true)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:inbox_update, _payload}, socket) do
    {:noreply, refresh_inbox(socket)}
  end

  def handle_info({:vault_request_pending, _pub}, socket) do
    {:noreply, refresh_approval_cards(socket)}
  end

  def handle_info({:vault_request_resolved, _pub}, socket) do
    {:noreply, refresh_approval_cards(socket)}
  end

  def handle_info(%{event: "presence_diff", payload: _diff}, socket) do
    conv = socket.assigns.conversation

    if conv do
      presence = presence_map(conv.id)

      {:noreply,
       assign(socket,
         presence: presence,
         peer_typing?: peer_typing?(presence, socket.assigns.current_user.id)
       )}
    else
      {:noreply, socket}
    end
  end

  defp decide_approval(socket, id, action) do
    req_id = parse_id(id)
    pin = Map.get(socket.assigns.approval_pins, req_id, "")
    user_id = socket.assigns.current_user.id

    result =
      case action do
        :approve ->
          VaultRequests.approve(user_id, req_id, pin, :once, %{
            "actor" => "notingen-messages",
            "device_confirmed" => true
          })

        :deny ->
          VaultRequests.deny(user_id, req_id, pin, %{"actor" => "notingen-messages"})
      end

    case result do
      {:ok, pub} ->
        note =
          cond do
            action == :deny ->
              "İstek reddedildi"

            pub.status == "pending" ->
              "Onay kaydedildi · #{pub.approved_count} / #{pub.required_approvals}"

            true ->
              "Onaylandı"
          end

        {:noreply,
         socket
         |> refresh_approval_cards()
         |> assign(pin_configured?: true)
         |> put_flash(:info, note)}

      {:error, :pin_invalid} ->
        {:noreply, put_flash(socket, :error, "PIN hatalı")}

      {:error, :pin_required} ->
        {:noreply, put_flash(socket, :error, "Onay için PIN girin (ilk seferde kaydedilir)")}

      {:error, :already_decided} ->
        {:noreply, put_flash(socket, :error, "Bu isteğe zaten karar verdiniz")}

      {:error, {:not_pending, status}} ->
        {:noreply,
         socket
         |> refresh_approval_cards()
         |> put_flash(:error, "İstek artık beklemiyor (#{status})")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Onay işlemi tamamlanamadı")}
    end
  end

  defp refresh_approval_cards(socket) do
    conv = socket.assigns.conversation

    if conv do
      messages = Messaging.list_messages(socket.assigns.current_user.id, conv.id)

      socket
      |> assign(approval_cards: load_approval_cards(socket.assigns.current_user.id, messages))
      |> stream(:messages, messages, reset: true)
    else
      socket
    end
  end

  defp load_approval_cards(user_id, messages) do
    messages
    |> Enum.filter(fn msg ->
      Map.get(msg, :attachment_type) == "vault_request" and Map.get(msg, :attachment_id)
    end)
    |> Enum.map(&Map.get(&1, :attachment_id))
    |> Enum.uniq()
    |> Map.new(fn id ->
      case VaultRequests.get(user_id, id) do
        {:ok, req} -> {id, VaultRequests.public(req)}
        _ -> {id, nil}
      end
    end)
    |> Enum.reject(fn {_id, card} -> is_nil(card) end)
    |> Map.new()
  end

  defp refresh_inbox(socket) do
    conversations =
      if socket.assigns[:inbox_query] not in [nil, ""] do
        Messaging.search_conversations(socket.assigns.current_user.id, socket.assigns.inbox_query)
      else
        Messaging.list_conversations(socket.assigns.current_user.id)
      end

    unread = Enum.reduce(conversations, 0, &(&1.unread_count + &2))
    assign(socket, conversations: conversations, unread: unread)
  end

  defp refresh_spaces(socket) do
    assign(socket, spaces: Messaging.list_spaces(socket.assigns.current_user.id))
  end

  defp presence_map(conversation_id), do: Presence.list(Messaging.topic(conversation_id))

  defp maybe_set_typing(socket, typing?) do
    conv = socket.assigns.conversation
    user_id = socket.assigns.current_user.id

    if conv && connected?(socket) do
      Presence.update(self(), Messaging.topic(conv.id), user_id, fn meta ->
        Map.put(meta, :typing, typing?)
      end)
    end

    socket
  end

  defp peer_typing?(presence, self_id) do
    presence
    |> Enum.any?(fn {key, %{metas: metas}} ->
      to_string(key) != to_string(self_id) and Enum.any?(metas, &Map.get(&1, :typing))
    end)
  end

  defp find_stream_message(socket, id) do
    id = parse_id(id)

    Messaging.list_messages(socket.assigns.current_user.id, socket.assigns.conversation.id)
    |> Enum.find(&(to_string(&1.id) == to_string(id)))
  end

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {i, _} -> i
      _ -> nil
    end
  end

  defp normalize_message(%Messaging.Message{} = m), do: m

  defp normalize_message(%{} = m) do
    %{
      id: m[:id] || m["id"],
      body: m[:body] || m["body"],
      user_id: m[:user_id] || m["user_id"],
      client_id: m[:client_id] || m["client_id"],
      pending: m[:pending] || m["pending"] || false,
      user_email: m[:user_email] || m["user_email"],
      inserted_at: m[:inserted_at] || m["inserted_at"],
      edited_at: m[:edited_at] || m["edited_at"],
      deleted_at: m[:deleted_at] || m["deleted_at"],
      reply_preview: m[:reply_preview] || m["reply_preview"],
      media_kind: m[:media_kind] || m["media_kind"],
      media_url: m[:media_url] || m["media_url"],
      media_thumb_url: m[:media_thumb_url] || m["media_thumb_url"],
      media_meta: m[:media_meta] || m["media_meta"] || %{},
      reactions: m[:reactions] || m["reactions"] || [],
      attachment_type: m[:attachment_type] || m["attachment_type"],
      attachment_id: m[:attachment_id] || m["attachment_id"],
      forwarded: m[:forwarded] || m["forwarded"] || false
    }
  end

  defp normalize_message(_), do: nil

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="messages"
      title={@page_title}
      unread={@unread}
      show_fab={false}
      compact_header={not is_nil(@conversation)}
    >
      <%= if @conversation do %>
        <section
          id="chat-thread"
          class="chat-thread flex min-w-0 flex-col overflow-x-hidden"
          phx-hook="ChatThread"
          data-conversation-id={@conversation.id}
          data-last-latency-ms={@last_latency_ms}
        >
          <header id="chat-header" class="chat-header mb-2 flex min-w-0 items-center gap-2">
            <button
              id="chat-back"
              type="button"
              class="ntg-icon-btn"
              phx-click="back"
              aria-label="Liste"
            >
              <.icon name="hero-chevron-left" class="size-5" />
            </button>
            <div
              class="chat-avatar"
              style={"background: #{@conversation.avatar_accent || "oklch(45% 0.14 262)"}"}
            >
              {@conversation.avatar_initial || "?"}
            </div>
            <div class="min-w-0 flex-1">
              <p class="truncate text-sm font-semibold">{@conversation.title_display}</p>
              <p id="chat-presence" class="truncate text-xs opacity-60">
                {presence_label(
                  @presence,
                  @peer_typing?,
                  @current_user.id,
                  @conversation.peer_last_seen
                )}
              </p>
            </div>
            <button
              :if={@jump_unread?}
              id="jump-unread"
              type="button"
              class="ntg-chip-btn"
              phx-click="jump_unread"
            >
              Okunmamış
            </button>
          </header>

          <div
            id="chat-messages"
            phx-update="stream"
            class="chat-messages flex-1 space-y-1 overflow-y-auto overflow-x-hidden"
          >
            <div id="chat-empty" class="hidden only:block px-2 py-8 text-center text-sm opacity-60">
              İlk mesajı yazın.
            </div>
            <div
              :for={{id, msg} <- @streams.messages}
              id={id}
              class={[
                "chat-bubble-row",
                msg_mine?(msg, @current_user.id) && "is-mine",
                Map.get(msg, :pending) && "is-pending"
              ]}
              data-receipt={receipt_state(msg, @current_user.id, @peer_last_read_at)}
              data-day={day_key(msg)}
              phx-click={
                if(Map.get(msg, :attachment_type) == "vault_request",
                  do: nil,
                  else: "open_actions"
                )
              }
              phx-value-id={msg.id}
            >
              <div class="chat-bubble">
                <div :if={Map.get(msg, :reply_preview)} class="chat-quote mb-1">
                  <p class="truncate text-[11px] opacity-70">
                    {Map.get(msg.reply_preview, :user_email) ||
                      Map.get(msg.reply_preview, "user_email") || "Yanıt"}
                  </p>
                  <p class="truncate text-xs">
                    {Map.get(msg.reply_preview, :body) || Map.get(msg.reply_preview, "body")}
                  </p>
                </div>
                <div
                  :if={Map.get(msg, :media_kind) == "link"}
                  class="chat-link-card mb-1"
                >
                  <p class="text-xs opacity-60">
                    {Map.get(msg.media_meta || %{}, "domain") ||
                      Map.get(msg.media_meta || %{}, :domain)}
                  </p>
                  <p class="text-sm font-semibold">
                    {Map.get(msg.media_meta || %{}, "title") || Map.get(msg.media_meta || %{}, :title) ||
                      msg.media_url}
                  </p>
                </div>
                <p class="whitespace-pre-wrap break-words text-sm">{msg.body}</p>
                <.link
                  :if={
                    Map.get(msg, :attachment_type) == "skill_path_attempt" and
                      Map.get(msg, :attachment_id)
                  }
                  id={"msg-skill-#{msg.id}"}
                  navigate={~p"/admin/notingen/gelisim/inceleme"}
                  class="btn btn-primary btn-sm mt-2 min-h-11 w-full"
                >
                  Denemeyi incele
                </.link>
                <.link
                  :if={
                    Map.get(msg, :attachment_type) in ["hub_entry", "card"] and
                      Map.get(msg, :attachment_id)
                  }
                  id={"msg-note-#{msg.id}"}
                  navigate={~p"/admin/notingen/n/#{Map.get(msg, :attachment_id)}"}
                  class="btn btn-primary btn-sm mt-2 min-h-11 w-full"
                >
                  Notu aç
                </.link>
                <%= if Map.get(msg, :attachment_type) == "vault_request" and Map.get(msg, :attachment_id) do %>
                  <% card = Map.get(@approval_cards, Map.get(msg, :attachment_id)) %>
                  <%= if card do %>
                    <.card
                      id={"msg-approval-card-#{msg.id}"}
                      card={card}
                      pin={Map.get(@approval_pins, card.id, "")}
                      pin_configured?={@pin_configured?}
                      current_user_id={@current_user.id}
                      compact={true}
                    />
                  <% else %>
                    <.link
                      id={"msg-approval-#{msg.id}"}
                      navigate={~p"/admin/approvals"}
                      class="btn btn-primary btn-sm mt-2 min-h-11 w-full"
                    >
                      Onayı aç
                    </.link>
                  <% end %>
                <% end %>
                <div
                  :if={Map.get(msg, :reactions) not in [nil, []]}
                  class="mt-1 flex flex-wrap gap-1"
                >
                  <button
                    :for={r <- msg.reactions}
                    type="button"
                    class="chat-reaction"
                    phx-click="react"
                    phx-value-id={msg.id}
                    phx-value-emoji={r[:emoji] || r["emoji"]}
                  >
                    {r[:emoji] || r["emoji"]} {r[:count] || r["count"]}
                  </button>
                </div>
                <p class="chat-meta mt-1 flex items-center justify-end gap-1 text-[10px] opacity-60">
                  <span :if={Map.get(msg, :edited_at)} class="opacity-50">düzenlendi</span>
                  <span>{if Map.get(msg, :pending), do: "…", else: time_label(msg)}</span>
                  <span
                    :if={msg_mine?(msg, @current_user.id)}
                    id={"receipt-#{msg.id}"}
                    class="chat-receipt"
                    aria-label={receipt_label(msg, @current_user.id, @peer_last_read_at)}
                  >
                    {receipt_ticks(msg, @current_user.id, @peer_last_read_at)}
                  </span>
                </p>
              </div>
            </div>
          </div>

          <div :if={@reply_to} id="reply-bar" class="reply-bar">
            <div class="min-w-0 flex-1">
              <p class="text-xs font-semibold">Yanıt</p>
              <p class="truncate text-xs opacity-70">{@reply_to.body}</p>
            </div>
            <button type="button" class="ntg-icon-btn" phx-click="cancel_reply" aria-label="Vazgeç">
              <.icon name="hero-x-mark" class="size-4" />
            </button>
          </div>

          <form
            :if={@edit_id}
            id="edit-form"
            phx-submit="save_edit"
            class="mb-2 flex gap-2"
          >
            <input type="hidden" name="message_id" value={@edit_id} />
            <input
              name="body"
              value={@edit_body}
              class="input input-bordered min-h-11 min-w-0 flex-1"
              id="edit-input"
            />
            <button type="submit" class="btn btn-primary min-h-11">Kaydet</button>
            <button type="button" class="btn btn-ghost min-h-11" phx-click="cancel_edit">
              Vazgeç
            </button>
          </form>

          <form
            id="chat-composer"
            phx-submit="send"
            phx-change="composer"
            class="chat-composer mt-2 flex min-w-0 gap-2"
          >
            <input type="hidden" name="client_id" id="chat-client-id" value="" />
            <input
              id="chat-input"
              type="text"
              name="body"
              value={@composer}
              autocomplete="off"
              enterkeyhint="send"
              placeholder="Mesaj"
              class="input input-bordered min-h-11 min-w-0 flex-1"
              aria-label="Mesaj"
              phx-debounce="120"
            />
            <button
              id="chat-send"
              type="submit"
              class="btn btn-primary min-h-11 min-w-11"
              aria-label="Gönder"
            >
              <.icon name="hero-paper-airplane" class="size-5" />
            </button>
          </form>
          <p :if={@last_latency_ms} id="chat-latency" class="mt-1 text-[10px] opacity-50">
            Gidiş: {@last_latency_ms} ms
          </p>
        </section>

        <div
          :if={@action_msg}
          id="msg-actions"
          class="ntg-sheet-backdrop"
          phx-click="close_actions"
        >
          <div class="ntg-sheet" id="msg-actions-panel" phx-click-away="close_actions">
            <div class="mx-auto mb-3 h-1 w-10 rounded-full bg-base-300"></div>
            <p class="mb-3 text-sm font-semibold">Mesaj</p>
            <div class="flex flex-wrap gap-2">
              <button
                :for={emoji <- Messaging.allowed_emojis()}
                type="button"
                class="ntg-icon-btn text-lg"
                phx-click="react"
                phx-value-id={@action_msg.id}
                phx-value-emoji={emoji}
              >
                {emoji}
              </button>
            </div>
            <div class="mt-3 grid gap-1">
              <button
                type="button"
                class="ntg-menu-item"
                phx-click="reply"
                phx-value-id={@action_msg.id}
              >
                Yanıtla
              </button>
              <button
                :if={msg_mine?(@action_msg, @current_user.id)}
                type="button"
                class="ntg-menu-item"
                phx-click="start_edit"
                phx-value-id={@action_msg.id}
              >
                Düzenle
              </button>
              <button
                :if={msg_mine?(@action_msg, @current_user.id)}
                type="button"
                class="ntg-menu-item text-error"
                phx-click="delete_message"
                phx-value-id={@action_msg.id}
                data-confirm="Herkes için silinsin mi?"
              >
                Herkes için sil
              </button>
            </div>
          </div>
        </div>
      <% else %>
        <section id="messages-home" class="grid min-w-0 gap-3 overflow-x-hidden">
          <div id="messages-toolbar" class="flex min-w-0 items-center gap-2">
            <form id="inbox-search" phx-change="search_inbox" class="min-w-0 flex-1">
              <input
                id="inbox-search-input"
                type="search"
                name="q"
                value={@inbox_query}
                placeholder={gettext("Search chats")}
                class="ntg-search"
                aria-label={gettext("Search chats")}
                phx-debounce="200"
              />
            </form>
            <button
              id="messages-new"
              type="button"
              class="btn btn-primary btn-sm min-h-11 min-w-11 shrink-0 px-0"
              phx-click="open_compose"
              aria-label={gettext("New chat")}
              title={gettext("New chat")}
            >
              <.icon name="hero-plus" class="size-5" />
            </button>
          </div>

          <div id="conversation-list" class="grid gap-1">
            <p
              :if={@conversations == []}
              id="messages-empty"
              class="py-8 text-center text-sm opacity-60"
            >
              {gettext("No chats yet. Tap + to start one.")}
            </p>
            <div
              :for={c <- @conversations}
              id={"conv-#{c.id}"}
              class="conversation-row group"
            >
              <button
                type="button"
                class="flex min-w-0 flex-1 items-center gap-3 text-left"
                phx-click="open"
                phx-value-id={c.id}
              >
                <div class="chat-avatar" style={"background: #{c.avatar_accent}"}>
                  {c.avatar_initial}
                </div>
                <div class="min-w-0 flex-1">
                  <div class="flex items-center gap-2">
                    <p class="truncate font-medium">
                      <span :if={c.pinned}>📌 </span>{c.title_display}
                    </p>
                    <span class="ml-auto shrink-0 text-[10px] opacity-50">
                      {preview_time(c.last_message)}
                    </span>
                  </div>
                  <p class="truncate text-xs opacity-60">
                    {(c.last_message && c.last_message.body) || gettext("New chat")}
                  </p>
                </div>
                <span :if={c.unread_count > 0} class="badge badge-primary">{c.unread_count}</span>
              </button>
              <div class="flex shrink-0 flex-col gap-1 opacity-80">
                <button
                  type="button"
                  id={"pin-conv-#{c.id}"}
                  class="ntg-icon-btn"
                  phx-click="toggle_pin"
                  phx-value-id={c.id}
                  aria-label={gettext("Pin")}
                >
                  <.icon name="hero-bookmark" class="size-4" />
                </button>
                <button
                  type="button"
                  id={"mute-conv-#{c.id}"}
                  class="ntg-icon-btn"
                  phx-click="toggle_mute"
                  phx-value-id={c.id}
                  aria-label={gettext("Mute")}
                >
                  <.icon name="hero-bell-slash" class="size-4" />
                </button>
              </div>
            </div>
          </div>
        </section>

        <div
          :if={@compose_open?}
          id="messages-new-sheet"
          class="ntg-sheet-backdrop"
          phx-click="close_compose"
        >
          <div class="ntg-sheet" id="messages-new-panel" phx-click-away="close_compose">
            <div class="mx-auto mb-3 h-1 w-10 rounded-full bg-base-300"></div>
            <div class="mb-3 flex items-center justify-between gap-2">
              <p class="text-sm font-semibold">{gettext("New chat")}</p>
              <button
                id="close-compose"
                type="button"
                class="ntg-icon-btn"
                phx-click="close_compose"
                aria-label={gettext("Close")}
              >
                <.icon name="hero-x-mark" class="size-4" />
              </button>
            </div>

            <form id="peer-search" phx-change="search_peers" class="grid gap-2">
              <input
                id="peer-search-input"
                type="search"
                name="q"
                value={@peer_query}
                placeholder={gettext("New chat (email)")}
                class="input input-bordered min-h-11 w-full"
                aria-label={gettext("Search people")}
              />
            </form>
            <div :if={@peers != []} id="peer-results" class="mt-2 grid gap-1">
              <button
                :for={peer <- @peers}
                id={"peer-#{peer.id}"}
                type="button"
                class="conversation-row"
                phx-click="start_chat"
                phx-value-id={peer.id}
              >
                <div class="chat-avatar" style={"background: #{avatar_accent(peer.email)}"}>
                  {avatar_initial(peer.email)}
                </div>
                <div class="min-w-0 flex-1 text-left">
                  <p class="truncate font-medium">{peer.email}</p>
                </div>
              </button>
            </div>

            <div id="spaces-panel" class="ntg-list-card mt-4">
              <p class="text-sm font-semibold">{gettext("Spaces")}</p>
              <form id="create-space" phx-submit="create_space" class="mt-2 flex gap-2">
                <input
                  name="name"
                  class="input input-bordered min-h-11 min-w-0 flex-1"
                  placeholder={gettext("Space name")}
                  required
                />
                <button type="submit" class="btn btn-primary min-h-11">{gettext("Create")}</button>
              </form>
              <form id="join-space" phx-submit="join_invite" class="mt-2 flex gap-2">
                <input
                  name="token"
                  class="input input-bordered min-h-11 min-w-0 flex-1"
                  placeholder={gettext("Invite code")}
                  required
                />
                <button type="submit" class="btn btn-outline min-h-11">{gettext("Join")}</button>
              </form>
              <div :if={@spaces != []} class="mt-2 grid gap-1">
                <p :for={space <- @spaces} id={"space-#{space.id}"} class="text-sm opacity-80">
                  {space.name}
                  <span class="opacity-50">· {gettext("private")}</span>
                </p>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp msg_mine?(%{user_id: uid}, uid), do: true
  defp msg_mine?(_, _), do: false

  defp time_label(%{inserted_at: %DateTime{} = dt}), do: Calendar.strftime(dt, "%H:%M")
  defp time_label(_), do: ""

  defp preview_time(%{inserted_at: %DateTime{} = dt}), do: Calendar.strftime(dt, "%H:%M")
  defp preview_time(_), do: ""

  defp day_key(%{inserted_at: %DateTime{} = dt}), do: Date.to_iso8601(DateTime.to_date(dt))
  defp day_key(_), do: ""

  defp receipt_state(msg, me, peer_read) do
    cond do
      not msg_mine?(msg, me) -> "none"
      Map.get(msg, :pending) -> "pending"
      Messaging.message_seen?(msg, peer_read) -> "seen"
      true -> "sent"
    end
  end

  defp receipt_ticks(msg, me, peer_read) do
    case receipt_state(msg, me, peer_read) do
      "pending" -> "·"
      "seen" -> "✓✓"
      "sent" -> "✓"
      _ -> ""
    end
  end

  defp receipt_label(msg, me, peer_read) do
    case receipt_state(msg, me, peer_read) do
      "pending" -> "gönderiliyor"
      "seen" -> "görüldü"
      "sent" -> "iletildi"
      _ -> ""
    end
  end

  defp presence_label(presence, typing?, self_id, last_seen) do
    cond do
      typing? ->
        "yazıyor…"

      online?(presence, self_id) ->
        "çevrimiçi"

      match?(%DateTime{}, last_seen) ->
        "son görülme " <> Calendar.strftime(last_seen, "%d.%m %H:%M")

      true ->
        "çevrimdışı"
    end
  end

  defp online?(presence, self_id) do
    presence
    |> Map.keys()
    |> Enum.reject(&(to_string(&1) == to_string(self_id)))
    |> Enum.any?()
  end

  defp avatar_initial(email), do: EAnyPanel.LinkPreview.initial_for_card(email)
  defp avatar_accent(email), do: EAnyPanel.LinkPreview.accent_for_card(email)
end
