defmodule EAnyPanelWeb.MobileShell do
  @moduledoc "Mobile-first NOTINGEN chrome: bottom tabs on phones, grouped left menu on desktop."

  use Phoenix.Component
  use Gettext, backend: EAnyPanelWeb.Gettext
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
  attr :fab_label, :string, default: "Add"
  attr :locale, :string, default: nil
  attr :unread, :integer, default: nil
  attr :inbox_badge, :integer, default: nil
  attr :compact_header, :boolean, default: false
  attr :force_dark, :boolean, default: true
  slot :inner_block, required: true
  slot :actions
  slot :fab

  def shell(assigns) do
    locale = assigns[:locale] || Gettext.get_locale(EAnyPanelWeb.Gettext)

    assigns =
      assigns
      |> assign(:locale, locale)
      |> assign(:unread, resolve_unread(assigns))
      |> assign(:inbox_badge, resolve_inbox_badge(assigns))
      |> assign(:active_nav, active_nav_items(scope_user(assigns[:scope])))

    ~H"""
    <Layouts.app flash={@flash} current_scope={@scope} hub={true}>
      <div
        id="notingen-shell"
        class={[
          "notingen-app min-h-screen w-full max-w-[100vw]",
          @force_dark && "notingen-dark",
          @active_nav != [] && "has-active-modules"
        ]}
        data-theme={if(@force_dark, do: "dark", else: nil)}
      >
        <div class="min-h-screen w-full md:flex md:items-start">
          <.desktop_nav
            current={@current}
            unread={@unread}
            locale={@locale}
            scope={@scope}
            active_nav={@active_nav}
          />
          <div class={[
            "notingen-main mx-auto min-w-0 w-full max-w-5xl flex-1 overflow-x-hidden px-3 pt-3 sm:px-4 sm:pt-4",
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
                <EAnyPanelWeb.LocaleSwitcher.switcher
                  locale={@locale}
                  to={~p"/admin/notingen"}
                  id="shell-locale"
                  compact={true}
                  class="hidden md:inline-flex [&_select]:min-w-[3.4rem] [&_select]:px-1.5"
                />
                <button
                  :if={!@compact_header}
                  id="header-search"
                  type="button"
                  class="ntg-icon-btn"
                  phx-click={JS.dispatch("quick-switcher:open", to: "#quick-switcher")}
                  aria-label={gettext("Search pages")}
                >
                  <.icon name="hero-magnifying-glass" class="size-5" />
                </button>
                {render_slot(@actions)}
                <div :if={!@compact_header} class="md:hidden">
                  <.logout_button
                    id="header-logout"
                    class="ntg-icon-btn min-h-11 px-2 text-sm font-medium"
                  />
                </div>
              </div>
            </header>
            {render_slot(@inner_block)}
          </div>
        </div>

        <.active_modules_bar items={@active_nav} current={@current} />

        <.bottom_tabs
          current={@current}
          unread={@unread}
          inbox_badge={@inbox_badge}
          locale={@locale}
          scope={@scope}
        />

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
          aria-label={gettext("Quick switcher")}
        >
          <div class="quick-switcher-panel">
            <input
              data-switcher-input
              type="search"
              class="input input-bordered min-h-11 w-full"
              placeholder={gettext("Command: NOT · #tag · @user · not …")}
              aria-label={gettext("Command field")}
            />
            <div id="quick-switcher-results" data-switcher-results class="quick-switcher-results">
            </div>
            <p class="mt-2 text-xs opacity-50">
              {gettext("Ctrl/Cmd+K · Enter runs · #tag · @user · Esc closes")}
            </p>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  attr :items, :list, default: []
  attr :current, :string, default: nil

  def active_modules_bar(assigns) do
    ~H"""
    <nav
      :if={@items != []}
      id="active-modules-nav"
      class="active-modules-nav"
      aria-label="Aktif modüller"
    >
      <.link
        :for={item <- @items}
        id={"active-nav-" <> item.id}
        navigate={item.href}
        class={["active-modules-chip", nav_current?(@current, item) && "is-active"]}
      >
        <.icon name={item.icon} class="size-4 shrink-0" />
        <span>{item.label}</span>
      </.link>
    </nav>
    """
  end

  attr :current, :string, default: nil
  attr :unread, :integer, default: 0
  attr :locale, :string, default: "en"
  attr :scope, :map, default: nil
  attr :active_nav, :list, default: []

  def desktop_nav(assigns) do
    active_nav =
      case assigns[:active_nav] do
        items when is_list(items) and items != [] -> items
        _ -> active_nav_items(scope_user(assigns[:scope]))
      end

    assigns =
      assigns
      |> assign(:active_nav, active_nav)
      |> assign(:desktop_groups, desktop_groups(scope_user(assigns[:scope]), active_nav))

    ~H"""
    <aside
      id="desktop-nav"
      class="sticky top-0 hidden h-screen w-60 shrink-0 flex-col overflow-y-auto border-r border-base-300 bg-base-100 p-4 md:flex"
      aria-label={gettext("Side menu")}
    >
      <.link
        navigate={~p"/admin/notingen"}
        class="ntg-nav-brand mb-5 flex items-center gap-2.5"
        aria-label="NOTINGEN"
      >
        <span class="ntg-brand-mark text-primary">
          <img src={~p"/images/logo.svg"} width="22" height="22" alt="NOTINGEN" />
        </span>
      </.link>
      <nav class="flex flex-1 flex-col gap-3">
        <div :for={{group, items} <- @desktop_groups}>
          <p class="mb-1 px-3 text-xs font-semibold uppercase tracking-wide opacity-60">{group}</p>
          <div class="flex flex-col gap-1">
            <.link
              :for={{id, href, label} <- items}
              id={"desktop-nav-" <> id}
              navigate={href}
              class={[
                "rounded-lg px-3 py-2 text-sm flex items-center justify-between gap-2",
                desktop_current?(@current, id) && "bg-primary text-primary-content",
                !desktop_current?(@current, id) && "hover:bg-base-200"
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
      <div class="mt-auto grid gap-2 border-t border-base-300 pt-3">
        <EAnyPanelWeb.LocaleSwitcher.switcher
          locale={@locale}
          to={~p"/admin/notingen"}
          id="desktop-locale"
          class="w-full [&_select]:w-full"
        />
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
  attr :inbox_badge, :integer, default: 0
  attr :locale, :string, default: "en"
  attr :scope, :map, default: nil

  def bottom_tabs(assigns) do
    assigns = assign(assigns, :more_sections, more_sections(scope_user(assigns[:scope])))

    ~H"""
    <nav id="mobile-tabbar" class="mobile-tabbar" aria-label={gettext("Main menu")}>
      <.link
        :for={{id, href, label, icon} <- tabs()}
        id={"tab-" <> id}
        navigate={href}
        class={["mobile-tab", @current == id && "is-active"]}
      >
        <span class="relative">
          <.icon name={icon} class="size-6" />
          <span
            :if={id == "inbox" and @inbox_badge > 0}
            id="tab-inbox-badge"
            class="tab-badge"
          >
            {min(@inbox_badge, 99)}
          </span>
        </span>
        <span>{label}</span>
      </.link>
      <details id="tab-more" class="mobile-tab more-tab">
        <summary id="tab-more-summary" class={[@current in more_ids() && "is-active"]}>
          <span class="relative">
            <.icon name="hero-user-circle" class="size-6" />
            <span :if={@unread > 0} id="tab-more-badge" class="tab-badge">
              {min(@unread, 99)}
            </span>
          </span>
          <span>{gettext("Me")}</span>
        </summary>
        <button
          type="button"
          class="more-backdrop"
          data-more-close
          tabindex="-1"
          aria-label={gettext("Close menu")}
        >
        </button>
        <div id="more-sheet" class="more-sheet" role="menu">
          <div class="more-sheet-toolbar">
            <span class="more-sheet-grab" aria-hidden="true"></span>
            <button type="button" id="more-sheet-close" class="more-sheet-close" data-more-close>
              {gettext("Close")}
            </button>
          </div>
          <div id="more-locale" class="px-3 pb-2">
            <EAnyPanelWeb.LocaleSwitcher.switcher
              locale={@locale}
              to={~p"/admin/notingen"}
              id="more-locale-switcher"
              class="w-full [&_select]:w-full"
            />
          </div>
          <.logout_button id="more-logout-top" class="more-sheet-link text-error" />
          <section
            :for={{sid, group, items} <- @more_sections}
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
            <.logout_button :if={sid == "diger"} id="more-logout" class="more-sheet-link text-error" />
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
        {gettext("Log out")}
      </button>
    </form>
    """
  end

  @doc "Every in-app page the quick switcher can open."
  def switcher_entries(user \\ nil) do
    [
      entry(gettext("Notes"), ~p"/admin/notingen", "notes not ara"),
      entry(gettext("Inbox"), ~p"/admin/notingen/gelen", "inbox gelen mesaj onay"),
      entry(
        gettext("Reminders"),
        ~p"/admin/notingen?view=reminders",
        "hatirlatici reminder todo"
      ),
      entry(gettext("Calendar"), ~p"/admin/notingen/takvim", "calendar takvim"),
      entry(gettext("Links"), ~p"/admin/notingen?view=links", "yer imi bookmark links"),
      entry(gettext("Passwords"), ~p"/admin/passwords", "parola sifre kasa passwords"),
      entry(gettext("Servers"), ~p"/admin/notingen/sunucular", "sunucu kimsufi docker ssh infra"),
      entry("Canlıya alma", ~p"/admin/notingen/deploy", "deploy onay kapisi canli"),
      entry(gettext("Domains"), ~p"/admin/notingen?view=domains", "domain hosting dns ssl"),
      entry(gettext("Today"), ~p"/admin/notingen/isler", "isler today"),
      entry(gettext("Files"), ~p"/admin/notingen/dosyalar", "dosya files"),
      entry(gettext("Approvals"), ~p"/admin/approvals", "onay approvals"),
      entry(gettext("Messages"), ~p"/admin/messages", "mesaj sohbet messages"),
      entry(gettext("Connect · Apps"), ~p"/admin/notingen/baglantilar", "bagla connector"),
      entry("Modules", ~p"/admin/notingen/moduller", "modul capability nodeingen"),
      entry("Sunucu ayrımı", ~p"/admin/notingen/sunucu-ayrimi", "self host node izolasyon onay"),
      entry(
        "Üyelik kotaları",
        ~p"/admin/notingen/kotalar",
        "kota quota cursor chatgpt antigravity"
      ),
      entry(gettext("Download app"), ~p"/admin/notingen/indir", "apk android"),
      entry(gettext("Profile"), ~p"/admin/profile", "hesap domain profile"),
      entry(gettext("API keys"), ~p"/admin/api-tokens", "api token"),
      entry("Botlar", ~p"/admin/notingen/botlar", "bot mcp cli skill ajan"),
      entry(gettext("Admin"), ~p"/admin/dashboard", "ops dashboard yonetim admin")
    ]
    |> maybe_skill_path_entry(user)
    |> maybe_akis_entry(user)
    |> maybe_active_nav_entries(user)
    |> reject_admin_unless_allowed(user)
  end

  defp entry(label, href, keywords) do
    %{label: label, href: href, keywords: keywords}
  end

  # Primary chrome: Notes · Inbox · Me. Filters live inside Notes.
  defp tabs do
    [
      {"notingen", ~p"/admin/notingen", gettext("Notes"), "hero-document-text"},
      {"inbox", ~p"/admin/notingen/gelen", gettext("Inbox"), "hero-inbox"}
    ]
  end

  defp more_sections(user) do
    [
      {"ben", gettext("Me"),
       [
         {"passwords", ~p"/admin/passwords", gettext("Passwords")},
         {"servers", ~p"/admin/notingen/sunucular", gettext("Servers")},
         {"approvals", ~p"/admin/approvals", gettext("Approvals")},
         {"work", ~p"/admin/notingen/isler", gettext("Today")},
         {"messages", ~p"/admin/messages", gettext("Messages")}
       ]},
      {"diger", gettext("More"),
       reject_admin_nav(
         maybe_akis_nav(
           maybe_skill_path_nav(
             [
               {"files", ~p"/admin/notingen/dosyalar", gettext("Files")},
               {"connectors", ~p"/admin/notingen/baglantilar", gettext("Connect")},
               {"modules", ~p"/admin/notingen/moduller", "Modules"},
               {"akis", ~p"/admin/notingen/akis", "Akış"},
               {"gelisim", ~p"/admin/notingen/gelisim", "Gelişim"},
               {"quotas", ~p"/admin/notingen/kotalar", "Üyelik kotaları"},
               {"apk", ~p"/admin/notingen/indir", gettext("Download app")},
               {"profile", ~p"/admin/profile", gettext("Profile")},
               {"api-tokens", ~p"/admin/api-tokens", gettext("API keys")},
               {"bots", ~p"/admin/notingen/botlar", "Botlar"},
               {"admin", ~p"/admin/dashboard", gettext("Admin")}
             ],
             user
           ),
           user
         ),
         user
       )}
    ]
  end

  defp more_ids do
    more_sections(nil)
    |> Enum.flat_map(fn {_sid, _group, items} -> Enum.map(items, &elem(&1, 0)) end)
    |> Kernel.++(["gelisim", "akis"])
    |> Enum.uniq()
  end

  defp desktop_groups(user, active_nav) do
    core = [
      {"NOTINGEN",
       [
         {"notingen", ~p"/admin/notingen", gettext("Notes")},
         {"inbox", ~p"/admin/notingen/gelen", gettext("Inbox")}
       ]}
    ]

    active =
      if active_nav == [] do
        []
      else
        [
          {"Aktif",
           Enum.map(active_nav, fn item ->
             {item.id, item.href, item.label}
           end)}
        ]
      end

    me = [
      {gettext("Me"),
       reject_admin_nav(
         [
           {"passwords", ~p"/admin/passwords", gettext("Passwords")},
           {"servers", ~p"/admin/notingen/sunucular", gettext("Servers")},
           {"approvals", ~p"/admin/approvals", gettext("Approvals")},
           {"work", ~p"/admin/notingen/isler", gettext("Today")},
           {"messages", ~p"/admin/messages", gettext("Messages")},
           {"quotas", ~p"/admin/notingen/kotalar", "Üyelik kotaları"},
           {"files", ~p"/admin/notingen/dosyalar", gettext("Files")},
           {"bots", ~p"/admin/notingen/botlar", "Botlar"},
           {"profile", ~p"/admin/profile", gettext("Profile")},
           {"admin", ~p"/admin/dashboard", gettext("Admin")}
         ],
         user
       )}
    ]

    core ++ active ++ me
  end

  defp maybe_skill_path_nav(items, user) do
    if skill_path_on?(user) do
      items
    else
      Enum.reject(items, fn {id, _href, _label} -> id == "gelisim" end)
    end
  end

  defp maybe_skill_path_entry(entries, user) do
    if skill_path_on?(user) do
      entries ++ [entry("Gelişim Yolu", ~p"/admin/notingen/gelisim", "gelisim futbol skill path")]
    else
      entries
    end
  end

  defp skill_path_on?(%{id: id}) when is_integer(id), do: EAnyPanel.SkillPath.enabled?(id)
  defp skill_path_on?(_), do: false

  defp maybe_akis_nav(items, user) do
    if akis_on?(user) do
      items
    else
      Enum.reject(items, fn {id, _href, _label} -> id == "akis" end)
    end
  end

  defp maybe_akis_entry(entries, user) do
    if akis_on?(user) do
      entries ++ [entry("Akış", ~p"/admin/notingen/akis", "akis feed rss pin")]
    else
      entries
    end
  end

  defp akis_on?(%{id: id}) when is_integer(id), do: EAnyPanel.Akis.enabled?(id)
  defp akis_on?(_), do: false

  defp active_nav_items(%{id: id}) when is_integer(id),
    do: EAnyPanel.Capabilities.enabled_nav_items(id)

  defp active_nav_items(_), do: []

  defp maybe_active_nav_entries(entries, %{id: id}) when is_integer(id) do
    extra =
      id
      |> EAnyPanel.Capabilities.enabled_nav_items()
      |> Enum.map(fn item -> entry(item.label, item.href, item.keywords) end)

    entries ++ extra
  end

  defp maybe_active_nav_entries(entries, _), do: entries

  defp nav_current?(current, item) do
    current == item.id or (item.capability == "skill_path" and current == "gelisim") or
      (item.id == "akis" and current == "akis")
  end

  defp desktop_current?(current, id) do
    current == id or (id == "gelisim" and current in skill_path_nav_ids())
  end

  defp skill_path_nav_ids do
    EAnyPanel.SkillPath.Packs.playable() |> Enum.map(& &1.id) |> Kernel.++(["gelisim"])
  end

  defp reject_admin_nav(items, user) do
    if show_admin_nav?(user) do
      items
    else
      Enum.reject(items, fn {id, _href, _label} -> id in ["admin", "servers"] end)
    end
  end

  defp reject_admin_unless_allowed(entries, user) do
    if show_admin_nav?(user) do
      entries
    else
      Enum.reject(entries, fn entry ->
        entry.href in [
          "/admin/dashboard",
          "/admin/notingen/sunucular",
          "/admin/notingen/deploy",
          "/admin/notingen/sunucu-ayrimi",
          "/admin/notingen/kotalar"
        ]
      end)
    end
  end

  defp show_admin_nav?(nil), do: false
  defp show_admin_nav?(user), do: EAnyPanel.Accounts.admin?(user)

  defp resolve_unread(%{unread: n}) when is_integer(n) and n >= 0, do: n

  defp resolve_unread(assigns) do
    case scope_user(assigns[:scope]) do
      %{id: id} when is_integer(id) -> cached_unread(id)
      _ -> 0
    end
  end

  defp resolve_inbox_badge(%{inbox_badge: n}) when is_integer(n) and n >= 0, do: n

  defp resolve_inbox_badge(assigns) do
    case scope_user(assigns[:scope]) do
      %{id: id} when is_integer(id) -> cached_inbox_badge(id)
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

  defp cached_inbox_badge(user_id) do
    key = {:notingen_nav_inbox_badge, user_id}

    case Process.get(key) do
      n when is_integer(n) ->
        n

      _ ->
        n = EAnyPanel.Inbox.summary(user_id).badge
        Process.put(key, n)
        n
    end
  end
end
