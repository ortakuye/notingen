defmodule EAnyPanelWeb.PersonalNav do
  @moduledoc """
  Shared navigation for the personal toolkit. The dashboard sidebar links
  to the same routes; this bar keeps them reachable from NOTINGEN on a phone.
  """

  use Phoenix.Component
  use EAnyPanelWeb, :verified_routes

  alias EAnyPanelWeb.Layouts

  attr :current, :string, default: nil

  def personal_nav(assigns) do
    ~H"""
    <nav
      id="personal-nav"
      class="mb-4 -mx-1 flex gap-2 overflow-x-auto px-1 pb-1"
      aria-label="Kişisel araçlar"
    >
      <.link
        :for={{id, href, label} <- links()}
        id={"nav-" <> id}
        navigate={href}
        class={["btn btn-sm shrink-0", @current == id && "btn-primary", @current != id && "btn-ghost"]}
      >
        {label}
      </.link>
    </nav>
    """
  end

  attr :flash, :map, required: true
  attr :scope, :map, required: true
  attr :current, :string, required: true
  attr :title, :string, required: true
  slot :inner_block, required: true
  slot :actions

  def toolkit(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@scope} hub={true}>
      <div class="mx-auto max-w-5xl px-4 py-6 pb-24">
        <.personal_nav current={@current} />
        <header class="mb-4 flex flex-wrap items-center justify-between gap-3">
          <div>
            <p class="text-sm font-semibold text-primary">NOTINGEN</p>
            <h1 class="text-2xl font-bold">{@title}</h1>
          </div>
          <div class="flex flex-wrap gap-2">{render_slot(@actions)}</div>
        </header>
        {render_slot(@inner_block)}
      </div>
    </Layouts.app>
    """
  end

  defp links do
    [
      {"notingen", ~p"/admin/notingen", "NOTINGEN"},
      {"documents", ~p"/admin/documents", "Dosyalar"},
      {"bookmarks", ~p"/admin/bookmarks", "Yer imleri"},
      {"link-save", ~p"/admin/links/save", "Bağlantı kaydet"},
      {"reminders", ~p"/admin/reminders", "Anımsatıcılar"},
      {"shopping", ~p"/admin/shopping", "Alışveriş"},
      {"prices", ~p"/admin/prices", "Fiyat takibi"},
      {"passwords", ~p"/admin/passwords", "Parolalar"},
      {"api-tokens", ~p"/admin/api-tokens", "API"},
      {"admin", ~p"/admin", "Panel"}
    ]
  end
end
