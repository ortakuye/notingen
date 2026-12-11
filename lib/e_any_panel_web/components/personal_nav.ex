defmodule EAnyPanelWeb.PersonalNav do
  @moduledoc """
  Shared navigation for the personal toolkit. Desktop keeps a grouped left
  menu visible; phones get the same groups as a short list of destinations.
  """

  use Phoenix.Component
  use EAnyPanelWeb, :verified_routes

  alias EAnyPanelWeb.Layouts

  attr :current, :string, default: nil

  def personal_nav(assigns) do
    ~H"""
    <nav
      id="personal-nav"
      class="mb-4 rounded-xl border border-base-300 bg-base-100 p-3 md:hidden"
      aria-label="Kişisel araçlar"
    >
      <p class="mb-2 text-sm font-semibold">Menü</p>
      <div :for={{group, items} <- groups()} class="mb-3 last:mb-0">
        <p class="mb-1 text-xs font-semibold uppercase tracking-wide opacity-60">{group}</p>
        <div class="grid grid-cols-2 gap-2">
          <.link
            :for={{id, href, label} <- items}
            id={"nav-" <> id}
            navigate={href}
            class={[
              "btn btn-sm justify-start",
              @current == id && "btn-primary",
              @current != id && "btn-ghost"
            ]}
          >
            {label}
          </.link>
        </div>
      </div>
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
      <div class="min-h-screen md:flex md:items-start">
        <.desktop_nav current={@current} />
        <div class="mx-auto min-w-0 max-w-5xl flex-1 px-4 py-6 pb-24">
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
      </div>
    </Layouts.app>
    """
  end

  attr :current, :string, default: nil

  def desktop_nav(assigns) do
    ~H"""
    <aside
      id="desktop-nav"
      class="sticky top-0 hidden h-screen w-60 shrink-0 flex-col overflow-y-auto border-r border-base-300 bg-base-100 p-4 md:flex"
      aria-label="Sol menü"
    >
      <.link navigate={~p"/admin/notingen"} class="mb-4 flex items-center gap-2">
        <img src={~p"/images/logo.svg"} width="28" alt="e-any" />
        <span class="font-bold">NOTINGEN</span>
      </.link>
      <nav class="flex flex-1 flex-col gap-3">
        <div :for={{group, items} <- groups()}>
          <p class="mb-1 px-3 text-xs font-semibold uppercase tracking-wide opacity-60">{group}</p>
          <div class="flex flex-col gap-1">
            <.link
              :for={{id, href, label} <- items}
              id={"desktop-nav-" <> id}
              navigate={href}
              class={[
                "rounded-lg px-3 py-2 text-sm",
                @current == id && "bg-primary text-primary-content",
                @current != id && "hover:bg-base-200"
              ]}
            >
              {label}
            </.link>
          </div>
        </div>
      </nav>
    </aside>
    """
  end

  defp groups do
    [
      {"Günlük",
       [
         {"notingen", ~p"/admin/notingen", "Notlar"},
         {"passwords", ~p"/admin/passwords", "Şifreler"}
       ]},
      {"Kayıtlar",
       [
         {"documents", ~p"/admin/documents", "Dosyalar"},
         {"bookmarks", ~p"/admin/bookmarks", "Yer imleri"},
         {"link-save", ~p"/admin/links/save", "Bağlantı kaydet"},
         {"alan", ~p"/admin/notingen/alan", "Çalışma alanı"}
       ]},
      {"Takip",
       [
         {"reminders", ~p"/admin/reminders", "Anımsatıcılar"},
         {"shopping", ~p"/admin/shopping", "Alışveriş"},
         {"prices", ~p"/admin/prices", "Fiyat takibi"}
       ]},
      {"Diğer",
       [
         {"api-tokens", ~p"/admin/api-tokens", "API"},
         {"admin", ~p"/admin", "Panel"}
       ]}
    ]
  end
end
