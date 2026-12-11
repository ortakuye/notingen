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
       messages: [],
       peers: [],
       peer_query: "",
       composer: "",
       presence: %{},
       last_latency_ms: nil,
       pending: %{}
     )
     |> stream(:messages, [])
     |> refresh_inbox()}
  end

  def handle_params(%{"id" => id}, _uri, socket) do
    user_id = socket.assigns.current_user.id
    conversation = Messaging.get_conversation!(user_id, id)
    messages = Messaging.list_messages(user_id, conversation.id)

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, Messaging.topic(conversation.id))

      {:ok, _} =
        Presence.track(self(), Messaging.topic(conversation.id), user_id, %{
          email: socket.assigns.current_user.email,
          online_at: System.system_time(:second)
        })
    end

    Messaging.mark_read(user_id, conversation.id)

    {:noreply,
     socket
     |> assign(
       conversation: conversation,
       page_title: conversation.title_display,
       presence: Presence.list(Messaging.topic(conversation.id))
     )
     |> stream(:messages, messages, reset: true)
     |> refresh_inbox()}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, conversation: nil, page_title: "Mesajlar")}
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
    {:noreply, assign(socket, composer: body)}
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
    message = payload.message
    client_id = payload[:client_id] || payload["client_id"]

    socket =
      if client_id && Map.has_key?(socket.assigns.pending, client_id) do
        socket
      else
        if message.user_id == socket.assigns.current_user.id and client_id do
          socket
          |> stream_delete(:messages, %{id: client_id})
          |> stream_insert(:messages, message)
        else
          stream_insert(socket, :messages, message)
        end
      end

    if socket.assigns.conversation do
      Messaging.mark_read(socket.assigns.current_user.id, socket.assigns.conversation.id)
    end

    {:noreply, refresh_inbox(socket)}
  end

  def handle_info({:inbox_update, _payload}, socket) do
    {:noreply, refresh_inbox(socket)}
  end

  def handle_info(%{event: "presence_diff", payload: _diff}, socket) do
    conv = socket.assigns.conversation

    if conv do
      {:noreply, assign(socket, presence: Presence.list(Messaging.topic(conv.id)))}
    else
      {:noreply, socket}
    end
  end

  defp refresh_inbox(socket) do
    conversations = Messaging.list_conversations(socket.assigns.current_user.id)
    unread = Enum.reduce(conversations, 0, &(&1.unread_count + &2))
    assign(socket, conversations: conversations, unread: unread)
  end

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
        >
          <div class="mb-2 flex items-center justify-between gap-2">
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
                {presence_label(@presence, @current_user.id)}
              </p>
            </div>
          </div>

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
            >
              <div class="chat-bubble">
                <p class="whitespace-pre-wrap break-words text-sm">{msg.body}</p>
                <p class="mt-1 text-[10px] opacity-60">
                  {if Map.get(msg, :pending), do: "…", else: time_label(msg)}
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

  defp presence_label(presence, self_id) do
    others =
      presence
      |> Map.keys()
      |> Enum.reject(&(to_string(&1) == to_string(self_id)))

    if others == [], do: "çevrimdışı", else: "çevrimiçi"
  end
end
