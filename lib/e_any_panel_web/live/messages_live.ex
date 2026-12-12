defmodule EAnyPanelWeb.MessagesLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Messaging
  alias EAnyPanelWeb.Presence

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, Messaging.user_topic(user.id))
    end

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: "Mesajlar",
       conversation: nil,
       peers: [],
       peer_query: "",
       composer: "",
       presence: %{},
       last_latency_ms: nil,
       peer_last_read_at: nil,
       peer_typing?: false,
       pending: %{}
     )
     |> stream(:messages, [])
     |> refresh_inbox()}
  end

  def handle_params(%{"id" => id}, _uri, socket) do
    user_id = socket.assigns.current_user.id
    conversation = Messaging.get_conversation!(user_id, id)
    messages = Messaging.list_messages(user_id, conversation.id)
    peer_read = Messaging.peer_last_read_at(conversation, user_id)

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, Messaging.topic(conversation.id))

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
       peer_typing?: false
     )
     |> stream(:messages, messages, reset: true)
     |> refresh_inbox()}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply,
     assign(socket,
       conversation: nil,
       page_title: "Mesajlar",
       peer_last_read_at: nil,
       peer_typing?: false
     )}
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

  def handle_event("start_chat", %{"id" => peer_id}, socket) do
    {:ok, conv} =
      Messaging.ensure_direct(socket.assigns.current_user.id, String.to_integer(peer_id))

    {:noreply, push_patch(socket, to: ~p"/admin/messages/#{conv.id}")}
  end

  def handle_event("open", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/messages/#{id}")}
  end

  def handle_event("back", _, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/messages")}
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

    if conv && String.trim(to_string(body || "")) != "" do
      optimistic = %{
        id: client_id,
        body: String.trim(body),
        user_id: socket.assigns.current_user.id,
        client_id: client_id,
        pending: true,
        user_email: socket.assigns.current_user.email,
        inserted_at: DateTime.utc_now()
      }

      send(self(), {:persist_message, conv.id, body, client_id, started})

      {:noreply,
       socket
       |> maybe_set_typing(false)
       |> assign(composer: "", pending: Map.put(socket.assigns.pending, client_id, started))
       |> stream_insert(:messages, optimistic)
       |> push_event("msg:clear_composer", %{})}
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

  def handle_info({:persist_message, conv_id, body, client_id, started}, socket) do
    case Messaging.send_message(socket.assigns.current_user.id, conv_id, body,
           client_id: client_id
         ) do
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

      {:error, _} ->
        {:noreply,
         socket
         |> assign(pending: Map.delete(socket.assigns.pending, client_id))
         |> put_flash(:error, "Gönderilemedi")
         |> stream_delete(:messages, %{id: client_id})}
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
    end

    {:noreply, refresh_inbox(socket)}
  end

  def handle_info({:read_receipt, payload}, socket) do
    peer_id = payload[:user_id] || payload["user_id"]
    read_at = payload[:last_read_at] || payload["last_read_at"]
    me = socket.assigns.current_user.id

    if peer_id && peer_id != me && socket.assigns.conversation do
      messages =
        Messaging.list_messages(me, socket.assigns.conversation.id)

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

  defp refresh_inbox(socket) do
    conversations = Messaging.list_conversations(socket.assigns.current_user.id)
    unread = Enum.reduce(conversations, 0, &(&1.unread_count + &2))
    assign(socket, conversations: conversations, unread: unread)
  end

  defp presence_map(conversation_id) do
    Presence.list(Messaging.topic(conversation_id))
  end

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

  defp normalize_message(%Messaging.Message{} = m), do: m

  defp normalize_message(%{} = m) do
    %{
      id: m[:id] || m["id"],
      body: m[:body] || m["body"],
      user_id: m[:user_id] || m["user_id"],
      client_id: m[:client_id] || m["client_id"],
      pending: m[:pending] || m["pending"] || false,
      user_email: m[:user_email] || m["user_email"],
      inserted_at: m[:inserted_at] || m["inserted_at"]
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
    >
      <%= if @conversation do %>
        <section
          id="chat-thread"
          class="chat-thread flex flex-col"
          phx-hook="ChatThread"
          data-conversation-id={@conversation.id}
          data-last-latency-ms={@last_latency_ms}
        >
          <header id="chat-header" class="chat-header mb-2 flex items-center justify-between gap-2">
            <button
              id="chat-back"
              type="button"
              class="btn btn-ghost btn-sm min-h-11"
              phx-click="back"
            >
              Liste
            </button>
            <div class="min-w-0 text-right">
              <p class="truncate text-sm font-semibold">{@conversation.title_display}</p>
              <p id="chat-presence" class="text-xs opacity-60">
                {presence_label(@presence, @peer_typing?, @current_user.id)}
              </p>
            </div>
          </header>

          <div
            id="chat-messages"
            phx-update="stream"
            class="chat-messages flex-1 space-y-2 overflow-y-auto"
          >
            <div
              id="chat-empty"
              class="hidden only:block px-2 py-8 text-center text-sm opacity-60"
            >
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
            >
              <div class="chat-bubble">
                <p class="whitespace-pre-wrap break-words text-sm">{msg.body}</p>
                <.link
                  :if={
                    Map.get(msg, :attachment_type) == "vault_request" and Map.get(msg, :attachment_id)
                  }
                  id={"msg-approval-#{msg.id}"}
                  navigate={~p"/admin/approvals"}
                  class="btn btn-primary btn-sm mt-2 min-h-11 w-full"
                >
                  Onayı aç
                </.link>
                <p class="chat-meta mt-1 flex items-center justify-end gap-1 text-[10px] opacity-60">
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

          <form
            id="chat-composer"
            phx-submit="send"
            phx-change="composer"
            class="chat-composer mt-2 flex gap-2"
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
              class="input input-bordered min-h-11 flex-1"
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
      <% else %>
        <section id="messages-home" class="grid gap-3">
          <form id="peer-search" phx-change="search_peers" class="grid gap-2">
            <input
              id="peer-search-input"
              type="search"
              name="q"
              value={@peer_query}
              placeholder="Kişi ara (e-posta)"
              class="input input-bordered min-h-11 w-full"
              aria-label="Kişi ara"
            />
          </form>
          <div :if={@peers != []} id="peer-results" class="grid gap-1">
            <button
              :for={peer <- @peers}
              id={"peer-#{peer.id}"}
              type="button"
              class="btn btn-ghost justify-start min-h-11"
              phx-click="start_chat"
              phx-value-id={peer.id}
            >
              {peer.email}
            </button>
          </div>

          <div id="conversation-list" class="grid gap-1">
            <p
              :if={@conversations == []}
              id="messages-empty"
              class="py-8 text-center text-sm opacity-60"
            >
              Henüz sohbet yok. Yukarıdan kişi arayın.
            </p>
            <button
              :for={c <- @conversations}
              id={"conv-#{c.id}"}
              type="button"
              class="conversation-row btn btn-ghost min-h-14 justify-start gap-3 px-3"
              phx-click="open"
              phx-value-id={c.id}
            >
              <div class="min-w-0 flex-1 text-left">
                <p class="truncate font-medium">{c.title_display}</p>
                <p class="truncate text-xs opacity-60">
                  {(c.last_message && c.last_message.body) || "Yeni sohbet"}
                </p>
              </div>
              <span :if={c.unread_count > 0} class="badge badge-primary">{c.unread_count}</span>
            </button>
          </div>
        </section>
      <% end %>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp msg_mine?(%{user_id: uid}, uid), do: true
  defp msg_mine?(_, _), do: false

  defp time_label(%{inserted_at: %DateTime{} = dt}), do: Calendar.strftime(dt, "%H:%M")
  defp time_label(_), do: ""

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

  defp presence_label(presence, typing?, self_id) do
    cond do
      typing? -> "yazıyor…"
      online?(presence, self_id) -> "çevrimiçi"
      true -> "çevrimdışı"
    end
  end

  defp online?(presence, self_id) do
    presence
    |> Map.keys()
    |> Enum.reject(&(to_string(&1) == to_string(self_id)))
    |> Enum.any?()
  end
end
