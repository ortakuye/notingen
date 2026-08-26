defmodule EAnyPanelWeb.DashboardLive do
  use EAnyPanelWeb, :live_view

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

  def render(%{live_action: :index} = assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <header class="flex items-center justify-between">
          <h1 class="text-2xl font-semibold">e-any panel</h1>
          <.form for={%{}} phx-submit="logout">
            <button type="submit" class="btn btn-ghost">Log out</button>
          </.form>
        </header>

        <p class="text-base-600">Signed in as <%= @current_user.email %>.</p>

        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div class="card bg-base-200 p-4">
            <p class="text-sm opacity-70">Users</p>
            <p class="text-3xl font-bold"><%= @user_count %></p>
          </div>
          <div class="card bg-base-200 p-4">
            <p class="text-sm opacity-70">Tools</p>
            <p class="text-3xl font-bold"><%= @tool_count %></p>
          </div>
          <div class="card bg-base-200 p-4">
            <p class="text-sm opacity-70">Bookmarks</p>
            <p class="text-3xl font-bold"><%= @bookmark_count %></p>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
