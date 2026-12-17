defmodule EAnyPanelWeb.MobileShell do
  @moduledoc "Mobile-first NOTINGEN chrome: bottom tabs on phones, grouped left menu on desktop."

  use Phoenix.Component
  use EAnyPanelWeb, :verified_routes

  import EAnyPanelWeb.CoreComponents
  import Phoenix.Controller, only: [get_csrf_token: 0]
  alias EAnyPanelWeb.Layouts
  alias Phoenix.LiveView.JS

  attr :flash, :map, required: true
  attr :scope, :map, required: true
  attr :current, :string, required: true
  attr :title, :string, required: true
  attr :show_fab, :boolean, default: false
  attr :fab_event, :string, default: "new"
  attr :fab_label, :string, default: "Ekle"
  attr :unread, :integer, default: nil
  attr :compact_header, :boolean, default: false
  attr :force_dark, :boolean, default: true
  slot :inner_block, required: true
  slot :actions
  slot :fab

  def shell(assigns) do
    assigns = assign(assigns, :unread, resolve_unread(assigns))

    ~H"""
    <Layouts.app flash={@flash} current_scope={@scope} hub={true}>
      <div
        id="notingen-shell"
        class={[
          "notingen-app min-h-screen w-full max-w-[100vw]",
          @force_dark && "notingen-dark"
        ]}
        data-theme={if(@force_dark, do: "dark", else: nil)}
      >
        <div class="min-h-screen w-full md:flex md:items-start">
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
                <button
                  id="header-search"
                  type="button"
                  class="ntg-icon-btn"
                  phx-click={JS.dispatch("quick-switcher:open", to: "#quick-switcher")}
                  aria-label="Sayfa ara"
                >
                  <.icon name="hero-magnifying-glass" class="size-5" />
                </button>
                {render_slot(@actions)}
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
              placeholder="Sayfa ara…"
              aria-label="Hızlı geçiş ara"
            />
            <div id="quick-switcher-results" data-switcher-results class="quick-switcher-results">
              <a
                :for={item <- switcher_entries()}
                class="switcher-item"
                href={item.href}
                data-switcher-link
              >
                {item.label}
              </a>
            </div>
            <p class="mt-2 text-xs opacity-50">Üstteki ara simgesi veya Ctrl/Cmd+K · Esc kapatır</p>
          </div>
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
              <span
                :if={id == "messages" and @unread > 0}
                id="desktop-messages-badge"
                class="badge badge-sm badge-secondary"
              >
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
    <nav id="mobile-tabbar" class="mobile-tabbar" aria-label="Ana menü">
      <.link
        :for={{id, href, label, icon} <- tabs()}
        id={"tab-" <> id}
        navigate={href}
        class={["mobile-tab", @current == id && "is-active"]}
      >
        <.icon name={icon} class="size-6" />
        <span>{label}</span>
      </.link>
      <details id="tab-more" class="mobile-tab more-tab">
        <summary id="tab-more-summary" class={[@current in more_ids() && "is-active"]}>
          <span class="relative">
            <.icon name="hero-ellipsis-horizontal" class="size-6" />
            <span :if={@unread > 0} id="tab-more-badge" class="tab-badge">
              {min(@unread, 99)}
            </span>
          </span>
          <span>Daha</span>
        </summary>
        <button
          type="button"
          class="more-backdrop"
          data-more-close
          tabindex="-1"
          aria-label="Menüyü kapat"
        >
        </button>
        <div id="more-sheet" class="more-sheet" role="menu">
          <div class="more-sheet-toolbar">
            <span class="more-sheet-grab" aria-hidden="true"></span>
            <button type="button" id="more-sheet-close" class="more-sheet-close" data-more-close>
              Kapat
            </button>
          </div>
          <section
            :for={{sid, group, items} <- more_sections(true)}
            id={"more-section-" <> sid}
            class="more-sheet-section"
          >
            <p class="more-sheet-heading">{group}</p>
            <.link
              :for={{id, href, label} <- items}
              id={"more-" <> id}
              navigate={href}
              class={["more-sheet-link", @current == id && "is-active"]}
            >
              <span>{label}</span>
              <span
                :if={id == "messages" and @unread > 0}
                id="more-messages-badge"
                class="more-row-badge"
              >
                {min(@unread, 99)}
              </span>
            </.link>
            <.logout_button :if={sid == "hesap"} id="more-logout" class="more-sheet-link text-error" />
          </section>
        </div>
      </details>
    </nav>
    """
  end

  attr :id, :string, required: true
  attr :class, :any, default: nil

  def logout_button(assigns) do
    ~H"""
    <form id={@id} action={~p"/logout"} method="post" class="block w-full">
      <input type="hidden" name="_method" value="delete" />
      <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
      <button type="submit" class={@class} id={@id <> "-btn"}>
        Çıkış yap
      </button>
    </form>
    """
  end

  @doc "Every in-app page the quick switcher can open."
  def switcher_entries do
    [
      entry("Bugün", ~p"/admin/notingen/isler", "isler"),
      entry("Notlar", ~p"/admin/notingen", "not"),
      entry("Dosyalar", ~p"/admin/notingen/dosyalar", "dosya"),
      entry("Takvim", ~p"/admin/notingen/takvim", "calendar"),
      entry("Şifreler", ~p"/admin/passwords", "parola sifre kasa"),
      entry("Onaylar", ~p"/admin/approvals", "onay"),
      entry("Mesajlar", ~p"/admin/messages", "mesaj sohbet"),
      entry("Yapılacaklar", ~p"/admin/notingen?view=todos", "todo"),
      entry("Alışveriş", ~p"/admin/notingen?view=shopping", "alisveris liste"),
      entry("Bağlantılar", ~p"/admin/notingen?view=links", "yer imi bookmark"),
      entry("Fiyatlar", ~p"/admin/notingen?view=prices", "fiyat"),
      entry("Akış", ~p"/admin/feed", "feed"),
      entry("Eşleşme", ~p"/admin/match", "match"),
      entry("Bağla · Uygulamalar", ~p"/admin/notingen/baglantilar", "bagla connector uygulama"),
      entry("Bağlantı kaydet", ~p"/admin/links/save", "link kaydet"),
      entry("Deneme sihirbazı", ~p"/admin/notingen/deneme", "deneme wizard"),
      entry("Uygulama indir", ~p"/admin/notingen/indir", "apk windows indir tauri"),
      entry("Profil", ~p"/admin/profile", "hesap"),
      entry("API anahtarları", ~p"/admin/api-tokens", "api token anahtar"),
      entry("Yönetim paneli", ~p"/admin/dashboard", "ops dashboard yonetim")
    ]
  end

  defp entry(label, href, keywords) do
    %{label: label, href: href, keywords: keywords}
  end

  defp tabs do
    [
      {"work", ~p"/admin/notingen/isler", "Bugün", "hero-clock"},
      {"notingen", ~p"/admin/notingen", "Notlar", "hero-document-text"},
      {"passwords", ~p"/admin/passwords", "Şifreler", "hero-key"},
      {"approvals", ~p"/admin/approvals", "Onaylar", "hero-shield-check"}
    ]
  end

  defp more_sections(include_files?) do
    daily =
      [
        {"messages", ~p"/admin/messages", "Mesajlar"},
        {"todos", ~p"/admin/notingen?view=todos", "Yapılacaklar"},
        {"shopping", ~p"/admin/notingen?view=shopping", "Alışveriş"},
        {"links", ~p"/admin/notingen?view=links", "Bağlantılar"},
        {"prices", ~p"/admin/notingen?view=prices", "Fiyatlar"}
      ] ++
        if(include_files?,
          do: [
            {"files", ~p"/admin/notingen/dosyalar", "Dosyalar"},
            {"calendar", ~p"/admin/notingen/takvim", "Takvim"}
          ],
          else: []
        )

    [
      {"gunluk", "Günlük", daily},
      {"paylasim", "Paylaşım",
       [
         {"feed", ~p"/admin/feed", "Akış"},
         {"match", ~p"/admin/match", "Eşleşme"}
       ]},
      {"araclar", "Araçlar",
       [
         {"connectors", ~p"/admin/notingen/baglantilar", "Bağla"},
         {"link-save", ~p"/admin/links/save", "Bağlantı kaydet"},
         {"wizard", ~p"/admin/notingen/deneme", "Deneme sihirbazı"},
         {"apk", ~p"/admin/notingen/indir", "Uygulama indir"}
       ]},
      {"hesap", "Hesap",
       [
         {"profile", ~p"/admin/profile", "Profil"},
         {"api-tokens", ~p"/admin/api-tokens", "API anahtarları"},
         {"admin", ~p"/admin/dashboard", "Yönetim paneli"}
       ]}
    ]
  end

  defp more_ids do
    more_sections(true)
    |> Enum.flat_map(fn {_sid, _group, items} -> Enum.map(items, &elem(&1, 0)) end)
  end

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
       ]}
    ] ++
      Enum.map(more_sections(false), fn {_sid, group, items} -> {group, items} end)
  end

  defp resolve_unread(%{unread: n}) when is_integer(n) and n >= 0, do: n

  defp resolve_unread(assigns) do
    case scope_user(assigns[:scope]) do
      %{id: id} when is_integer(id) -> cached_unread(id)
      _ -> 0
    end
  end

  defp scope_user(%{user: user}), do: user
  defp scope_user(_), do: nil

  defp cached_unread(user_id) do
    key = {:notingen_nav_unread, user_id}

    case Process.get(key) do
      n when is_integer(n) ->
        n

      _ ->
        n = EAnyPanel.Messaging.unread_total(user_id)
        Process.put(key, n)
        n
    end
  end
end
