defmodule EAnyPanelWeb.ProfileLive do
  use EAnyPanelWeb, :live_view

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     assign(socket,
       current_scope: %{user: user},
       page_title: "Profil"
     )}
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="profile"
      title="Profil"
    >
      <section id="profile-home" class="rounded-xl border border-base-300 bg-base-100 p-5">
        <p class="font-semibold">{@current_user.email}</p>
        <p class="mt-2 text-sm opacity-70">
          Kişisel notlar ve şifreler siz paylaşmadıkça gizli kalır. Cihaz-içi kayıtlar sunucuya gitmez.
        </p>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
