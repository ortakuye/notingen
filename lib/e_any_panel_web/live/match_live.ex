defmodule EAnyPanelWeb.MatchLive do
  use EAnyPanelWeb, :live_view

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     assign(socket,
       current_scope: %{user: user},
       page_title: "Eşleşme",
       discoverable?: false
     )}
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="match"
      title="Eşleşme"
    >
      <section id="match-home" class="rounded-xl border border-base-300 bg-base-100 p-5">
        <h2 class="text-lg font-semibold">Eşleşme profili</h2>
        <p class="mt-2 text-sm opacity-70">
          Eşleşme yalnızca sizin doldurduğunuz teklif/arayış alanlarını kullanır.
          Not, liste veya şifre içerikleri asla eşleşmeye dahil edilmez.
        </p>
        <p id="match-empty" class="mt-4 text-sm opacity-60">
          Keşfedilebilir profil henüz kapalı (varsayılan).
        </p>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
