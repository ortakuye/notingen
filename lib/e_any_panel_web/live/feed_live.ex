defmodule EAnyPanelWeb.FeedLive do
  use EAnyPanelWeb, :live_view

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     assign(socket,
       current_scope: %{user: user},
       page_title: "Akış",
       posts: []
     )}
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="feed"
      title="Akış"
    >
      <section id="feed-home" class="rounded-xl border border-base-300 bg-base-100 p-5">
        <h2 class="text-lg font-semibold">Paylaşılanlar</h2>
        <p class="mt-2 text-sm opacity-70">
          Notlar varsayılan olarak gizli. Bir notu paylaşmadıkça burada ve public URL’de görünmez.
          Şifreler asla paylaşılamaz.
        </p>
        <p id="feed-empty" class="mt-4 text-sm opacity-60">Henüz paylaşım yok.</p>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
