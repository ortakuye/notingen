defmodule EAnyPanelWeb.DashboardLive do
  use EAnyPanelWeb, :live_view

  embed_templates "dashboard_live/*"

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    socket =
      socket
      |> assign(:current_scope, %{user: user})
      |> assign(:user_count, EAnyPanel.Accounts.user_count())
      |> assign(:tool_count, EAnyPanel.Panel.list_tools() |> length())
      |> assign(:bookmark_count, EAnyPanel.Panel.list_bookmarks() |> length())

    {:ok, socket}
  end
end
