defmodule EAnyPanelWeb.MobileShell do
  @moduledoc "Mobile-first NOTINGEN chrome: bottom tabs on phones, grouped left menu on desktop."

  use Phoenix.Component
  use EAnyPanelWeb, :verified_routes

  import EAnyPanelWeb.CoreComponents
  import Phoenix.Controller, only: [get_csrf_token: 0]
  alias EAnyPanelWeb.Layouts

  attr :flash, :map, required: true
  attr :scope, :map, required: true
  attr :current, :string, required: true
  attr :title, :string, required: true
  attr :show_fab, :boolean, default: false
  attr :fab_event, :string, default: "new"
  attr :fab_label, :string, default: "Ekle"
  attr :unread, :integer, default: 0
  attr :compact_header, :boolean, default: false
  attr :force_dark, :boolean, default: true
  slot :inner_block, required: true
  slot :actions
  slot :fab

  def shell(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@scope} hub={true}>
      <div
        id="notingen-shell"
        class={[
          "notingen-app min-h-screen w-full max-w-[100vw] overflow-x-hidden md:flex md:items-start",
          @force_dark && "notingen-dark"
        ]}
        data-theme={if(@force_dark, do: "dark", else: nil)}
      >
        <.desktop_nav current={@current} unread={@unread} />
        <div class={[
          "mx-auto min-w-0 w-full max-w-5xl flex-1 overflow-x-hidden px-3 pt-3 sm:px-4 sm:pt-4",
          "pb-[calc(5.5rem+env(safe-area-inset-bottom))] md:pb-8"
        ]}>
          <header
            id="notingen-header"
            class={[
              "mb-3 flex min-w-0 items-center justify-between gap-2",
              @compact_header && "mb-2"
            ]}
          >
            <div class="min-w-0 flex-1">
              <p class="ntg-brand text-primary">NOTINGEN</p>
              <h1 class={[
                "ntg-page-title truncate",
                @compact_header && "is-compact",
                !@compact_header && "is-hero"
              ]}>
                {@title}
              </h1>
            </div>
            <div class="flex shrink-0 items-center gap-1.5">
              {render_slot(@actions)}
              <.logout_button
                id="header-logout"
                class="ntg-icon-btn md:hidden"
              />
            </div>
          </header>
          {render_slot(@inner_block)}
        </div>
      </div>

      <.bottom_tabs current={@current} unread={@unread} />

      <button
        :if={@show_fab and @fab == []}
        id="mobile-fab"
        type="button"
        class="mobile-fab btn btn-primary btn-circle"
        phx-click={@fab_event}
        aria-label={@fab_label}
      >
        <.icon name="hero-plus" class="size-7" />
      </button>
      <div :if={@fab != []} class="mobile-fab">{render_slot(@fab)}</div>

      <div
        id="quick-switcher"
        phx-hook="QuickSwitcher"
        class="quick-switcher"
        hidden
        role="dialog"
        aria-label="Hızlı geçiş"
      >
        <div class="quick-switcher-panel">
          <input
            data-switcher-input
            type="search"
            class="input input-bordered min-h-11 w-full"
            placeholder="Git… (Ctrl/Cmd+K)"
            aria-label="Hızlı geçiş ara"
          />
          <div data-switcher-results class="quick-switcher-results"></div>
          <p class="mt-2 text-xs opacity-50">Ctrl/Cmd+K · Esc kapatır</p>
        </div>
      </div>
    </Layouts.app>
    """
  end

  attr :current, :string, default: nil
  attr :unread, :integer, default: 0

  def desktop_nav(assigns) do
    ~H"""
    <aside
      id="desktop-nav"
      class="sticky top-0 hidden h-screen w-60 shrink-0 flex-col overflow-y-auto border-r border-base-300 bg-base-100 p-4 md:flex"
      aria-label="Sol menü"
    >
      <.link navigate={~p"/admin/notingen"} class="ntg-nav-brand mb-5 flex items-center gap-2.5">
        <img src={~p"/images/logo.svg"} width="28" alt="e-any" />
        <span class="ntg-brand-word">NOTINGEN</span>
      </.link>
      <nav class="flex flex-1 flex-col gap-3">
        <div :for={{group, items} <- desktop_groups()}>
          <p class="mb-1 px-3 text-xs font-semibold uppercase tracking-wide opacity-60">{group}</p>
          <div class="flex flex-col gap-1">
            <.link
              :for={{id, href, label} <- items}
              id={"desktop-nav-" <> id}
              navigate={href}
              class={[
                "rounded-lg px-3 py-2 text-sm flex items-center justify-between gap-2",
                @current == id && "bg-primary text-primary-content",
                @current != id && "hover:bg-base-200"
              ]}
            >
              <span>{label}</span>
              <span :if={id == "messages" and @unread > 0} class="badge badge-sm badge-secondary">
                {@unread}
              </span>
            </.link>
          </div>
        </div>
      </nav>
      <div class="mt-auto border-t border-base-300 pt-3">
        <.logout_button
          id="desktop-logout"
          class="btn btn-ghost btn-sm min-h-11 w-full justify-start"
        />
      </div>
    </aside>
    """
  end

  attr :current, :string, default: nil
  attr :unread, :integer, default: 0

  def bottom_tabs(assigns) do
    ~H"""
    <nav id="mobile-tabbar" class="mobile-tabbar md:hidden" aria-label="Ana menü">
      <.link
        :for={{id, href, label, icon} <- tabs()}
        id={"tab-" <> id}
        navigate={href}
        class={["mobile-tab", @current == id && "is-active"]}
      >
        <span class="relative">
          <.icon name={icon} class="size-6" />
          <span :if={id == "messages" and @unread > 0} id="tab-messages-badge" class="tab-badge">
            {min(@unread, 99)}
          </span>
        </span>
        <span>{label}</span>
      </.link>
      <details id="tab-more" class="mobile-tab more-tab">
        <summary class={[@current in more_ids() && "is-active"]}>
          <.icon name="hero-ellipsis-horizontal" class="size-6" />
          <span>Daha</span>
        </summary>
        <div class="more-sheet">
          <.link
            :for={{id, href, label} <- more_links()}
            id={"more-" <> id}
            navigate={href}
            class="more-sheet-link"
          >
            {label}
          </.link>
          <.logout_button id="more-logout" class="more-sheet-link text-error" />
        </div>
      </details>
    </nav>
    """
  end

  attr :id, :string, required: true
  attr :class, :any, default: nil

  def logout_button(assigns) do
    ~H"""
    <form id={@id} action={~p"/logout"} method="post" class="inline">
      <input type="hidden" name="_method" value="delete" />
      <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
      <button type="submit" class={@class} id={@id <> "-btn"} aria-label="Çıkış yap">
        <%= if @id == "header-logout" do %>
          <.icon name="hero-arrow-right-on-rectangle" class="size-5" />
          <span class="sr-only">Çıkış yap</span>
        <% else %>
          Çıkış yap
        <% end %>
      </button>
    </form>
    """
  end

  defp tabs do
    [
      {"work", ~p"/admin/notingen/isler", "Bugün", "hero-clock"},
      {"notingen", ~p"/admin/notingen", "Notlar", "hero-document-text"},
      {"passwords", ~p"/admin/passwords", "Şifreler", "hero-key"},
      {"approvals", ~p"/admin/approvals", "Onaylar", "hero-shield-check"}
    ]
  end

  defp more_links do
    [
      {"messages", ~p"/admin/messages", "Mesajlar"},
      {"connectors", ~p"/admin/notingen/baglantilar", "Bağla"},
      {"todos", ~p"/admin/notingen?view=todos", "Yapılacaklar"},
      {"shopping", ~p"/admin/notingen?view=shopping", "Alışveriş"},
      {"links", ~p"/admin/notingen?view=links", "Bağlantılar"},
      {"prices", ~p"/admin/notingen?view=prices", "Fiyatlar"},
      {"feed", ~p"/admin/feed", "Akış"},
      {"match", ~p"/admin/match", "Eşleşme"},
      {"wizard", ~p"/admin/notingen/deneme", "Deneme sihirbazı"},
      {"apk", ~p"/admin/notingen/indir", "Android indir"},
      {"profile", ~p"/admin/profile", "Profil"},
      {"api-tokens", ~p"/admin/api-tokens", "API"},
      {"admin", ~p"/admin/dashboard", "Ops panel"}
    ]
  end

  defp more_ids, do: Enum.map(more_links(), &elem(&1, 0))

  defp desktop_groups do
    [
      {"NOTINGEN",
       [
         {"work", ~p"/admin/notingen/isler", "Bugün"},
         {"notingen", ~p"/admin/notingen", "Notlar"},
         {"files", ~p"/admin/notingen/dosyalar", "Dosyalar"},
         {"calendar", ~p"/admin/notingen/takvim", "Takvim"},
         {"passwords", ~p"/admin/passwords", "Şifreler"},
         {"approvals", ~p"/admin/approvals", "Onaylar"}
       ]},
      {"Daha", more_links()}
    ]
  end
end
