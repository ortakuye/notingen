defmodule EAnyPanelWeb.InboxLive do
  @moduledoc "Gelen — messages and approvals waiting on you."

  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Inbox, MembershipQuotas}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, "notingen:approvals:#{user.id}")
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, EAnyPanel.Messaging.user_topic(user.id))
    end

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: "Gelen",
       inbox: Inbox.summary(user.id),
       quota_alerts: MembershipQuotas.approaching(user.id)
     )}
  end

  def handle_info({:vault_request_pending, _}, socket), do: {:noreply, reload(socket)}
  def handle_info({:vault_request_resolved, _}, socket), do: {:noreply, reload(socket)}
  def handle_info({:inbox_update, _}, socket), do: {:noreply, reload(socket)}
  def handle_info(_, socket), do: {:noreply, socket}

  defp reload(socket) do
    user_id = socket.assigns.current_user.id

    assign(socket,
      inbox: Inbox.summary(user_id),
      quota_alerts: MembershipQuotas.approaching(user_id)
    )
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="inbox"
      title="Gelen"
      show_fab={false}
      unread={@inbox.unread_messages}
    >
      <section id="inbox-home" class="grid min-w-0 gap-4">
        <p class="text-sm opacity-70">
          Mesaj ve onay burada birikir. Notu aç, düzenle, Gönder ile çıkar.
        </p>

        <.link
          :if={@quota_alerts != []}
          id="quota-reset-strip"
          navigate={~p"/admin/notingen/kotalar"}
          class="rounded-2xl border border-warning/40 bg-warning/10 px-4 py-3"
        >
          <p class="text-sm font-semibold">Üyelik kotası sıfırlanması yaklaşıyor</p>
          <p class="mt-1 text-xs opacity-80">
            {length(@quota_alerts)} pencere. Kalan kotayı sıfırlanmadan önce kontrol et.
          </p>
        </.link>

        <div
          :if={@inbox.badge == 0}
          id="inbox-empty"
          class="rounded-2xl border border-dashed border-base-300 px-4 py-10 text-center text-sm opacity-80"
        >
          <div class="flex flex-col items-center gap-2">
            <.chip id="inbox-empty-slogan" name="notella" />
            <p class="opacity-70">
              {gettext("Inbox empty. Use + on Notes for a new note.")}
            </p>
          </div>
        </div>

        <section :if={@inbox.approvals != []} id="inbox-approvals" class="grid gap-2">
          <div class="flex items-center justify-between gap-2">
            <h2 class="text-sm font-semibold">Onaylar</h2>
            <.link navigate={~p"/admin/approvals"} class="text-xs link" id="inbox-all-approvals">
              Tümü
            </.link>
          </div>
          <.link
            :for={req <- @inbox.approvals}
            id={"inbox-approval-#{req.id}"}
            navigate={~p"/admin/approvals"}
            class="ntg-pin-card flex items-center justify-between gap-3 px-3 py-3"
          >
            <div class="min-w-0">
              <p class="truncate text-sm font-semibold">{req.title || "Onay"}</p>
              <p class="truncate text-xs opacity-60">{req.purpose || req.item_kind}</p>
            </div>
            <span class="badge badge-warning badge-sm shrink-0">Bekliyor</span>
          </.link>
        </section>

        <section :if={@inbox.conversations != []} id="inbox-messages" class="grid gap-2">
          <div class="flex items-center justify-between gap-2">
            <h2 class="text-sm font-semibold">Mesajlar</h2>
            <.link navigate={~p"/admin/messages"} class="text-xs link" id="inbox-all-messages">
              Tümü
            </.link>
          </div>
          <.link
            :for={conv <- @inbox.conversations}
            id={"inbox-conv-#{conv.id}"}
            navigate={~p"/admin/messages/#{conv.id}"}
            class="ntg-pin-card flex items-center justify-between gap-3 px-3 py-3"
          >
            <div class="min-w-0">
              <p class="truncate text-sm font-semibold">{conv.title_display || "Sohbet"}</p>
              <p class="truncate text-xs opacity-60">
                {(conv.last_message && conv.last_message.body) || "Yeni mesaj"}
              </p>
            </div>
            <span class="badge badge-secondary badge-sm shrink-0">
              {min(Map.get(conv, :unread_count, 0), 99)}
            </span>
          </.link>
        </section>

        <div class="grid gap-2 sm:grid-cols-2">
          <.link
            id="inbox-compose-note"
            navigate={~p"/admin/notingen"}
            class="btn btn-primary min-h-11"
          >
            Notlara dön
          </.link>
          <.link
            id="inbox-open-messages"
            navigate={~p"/admin/messages"}
            class="btn btn-outline min-h-11"
          >
            Tüm mesajlar
          </.link>
        </div>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
