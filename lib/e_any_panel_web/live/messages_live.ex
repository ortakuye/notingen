defmodule EAnyPanelWeb.MessagesLive do
  use EAnyPanelWeb, :live_view

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     assign(socket,
       current_scope: %{user: user},
       page_title: "Mesajlar",
       conversations: []
     )}
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="messages"
      title="Mesajlar"
      show_fab={false}
    >
      <section
        id="messages-home"
        class="rounded-xl border border-base-300 bg-base-100 p-5"
      >
        <h2 class="text-lg font-semibold">Sohbetler</h2>
        <p class="mt-2 text-sm opacity-70">
          Mesajlaşma bir sonraki adımda açılacak: bire bir ve grup sohbetleri,
          anlık teslimat, okundu bilgisi ve yazıyor göstergesi.
        </p>
        <p id="messages-empty" class="mt-4 text-sm opacity-60">Henüz sohbet yok.</p>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
