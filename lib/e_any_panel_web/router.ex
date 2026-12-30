defmodule EAnyPanelWeb.Router do
  use EAnyPanelWeb, :router

  import EAnyPanelWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {EAnyPanelWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug EAnyPanelWeb.Plugs.HostTenant
    plug EAnyPanelWeb.Plugs.Locale
    plug EAnyPanelWeb.Plugs.ModuleGate
  end

  # OAuth callbacks (esp. Azure form_post) cannot carry Phoenix CSRF tokens.
  # Assent still validates `state` from the authorize session.
  pipeline :oauth do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {EAnyPanelWeb.Layouts, :root}
    plug :put_secure_browser_headers
    plug EAnyPanelWeb.Plugs.HostTenant
    plug EAnyPanelWeb.Plugs.Locale
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :api_authenticated do
    plug :accepts, ["json"]
    plug EAnyPanelWeb.ApiTokenAuth
    plug EAnyPanelWeb.Plugs.ModuleGate
  end

  pipeline :deploy_request_api do
    plug :accepts, ["json"]
    plug EAnyPanelWeb.Plugs.DeployRequestAuth
  end

  pipeline :deployer_api do
    plug :accepts, ["json"]
    plug EAnyPanelWeb.Plugs.DeployerAuth
  end

  # Streamable HTTP MCP clients send Accept: application/json, text/event-stream
  # (and GET uses text/event-stream only). Do not force accepts: ["json"] alone.
  pipeline :mcp do
    plug EAnyPanelWeb.ApiTokenAuth
  end

  pipeline :blog do
    plug EAnyPanelWeb.Plugs.BlogMarkdown
    plug :accepts, ["html", "text"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug EAnyPanelWeb.Plugs.Locale
  end

  pipeline :auth_required do
    plug :fetch_current_user
    plug :require_authenticated_user
    plug EAnyPanelWeb.Plugs.ModuleGate
  end

  pipeline :auth_redirect do
    plug :fetch_current_user
    plug :redirect_if_user_is_authenticated
  end

  scope "/", EAnyPanelWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/c/:code", CoachInviteController, :enter
    get "/skills/notingen/SKILL.md", SkillController, :show
    get "/p/:slug", PublicNoteController, :show
    get "/locale/:locale", LocaleController, :update

    live_session :guest_approval,
      on_mount: [{EAnyPanelWeb.LocaleHook, :default}] do
      live "/g/:token", GuestApprovalLive, :show
    end
  end

  # Session mutation happens in a controller (websockets cannot write the Plug
  # session). The LiveView posts here with a signed token.
  scope "/", EAnyPanelWeb do
    pipe_through :browser

    post "/login", SessionController, :login
    post "/login/totp", SessionController, :totp
    post "/register", SessionController, :register
    get "/session/create", SessionController, :create
    get "/session/guest", SessionController, :start_guest
    delete "/logout", SessionController, :delete
  end

  scope "/auth", EAnyPanelWeb do
    pipe_through :oauth

    get "/:provider", AuthController, :request
    get "/:provider/callback", AuthController, :callback
    post "/:provider/callback", AuthController, :callback
  end

  # Public, redirect-if-authenticated routes (login / register).
  scope "/", EAnyPanelWeb do
    pipe_through [:browser, :auth_redirect]

    live_session :redirect_if_user_is_authenticated,
      on_mount: [
        {EAnyPanelWeb.UserAuth, :redirect_if_user_is_authenticated},
        {EAnyPanelWeb.LocaleHook, :default}
      ] do
      live "/login", SessionLive, :new
      live "/login/totp", SessionLive, :totp
      live "/register", RegisterLive, :new
    end
  end

  # Authenticated routes. Personal toolkit lives in NOTINGEN (HomeLive).
  scope "/", EAnyPanelWeb do
    pipe_through [:browser, :auth_required]

    post "/admin/notingen/hesap", SessionController, :claim
    get "/admin/documents/:id/download", DocumentController, :download
    get "/admin/notingen/n/:id/md", NoteMdController, :download
    get "/admin/bookmarks/export", BookmarkController, :export
    get "/admin/notingen/apk", ApkController, :download
    get "/admin/notingen/akis/paylas", AkisShareController, :create
    get "/admin/notingen/windows", DesktopController, :download_windows
    get "/admin/notingen/botlar/skill.md", SkillController, :download
    get "/admin/notingen/gelisim/medya/:id", SkillPathMediaController, :show
    get "/admin/notingen/blog/export", BlogExportController, :show
    get "/admin/notingen/medya/:token", NoteMediaController, :show
    post "/admin/notingen/n/:id/medya", NoteMediaController, :create

    # Legacy personal toolkit → NOTINGEN (data tables kept; UI folded)
    get "/admin", LegacyRedirectController, :admin_home
    get "/admin/shopping", LegacyRedirectController, :shopping
    get "/admin/reminders", LegacyRedirectController, :reminders
    get "/admin/lists", LegacyRedirectController, :lists
    get "/admin/bookmarks", LegacyRedirectController, :bookmarks
    get "/admin/documents", LegacyRedirectController, :documents
    get "/admin/prices", LegacyRedirectController, :prices
    get "/admin/notingen/alan", LegacyRedirectController, :alan
    get "/admin/notingen/domainler", LegacyRedirectController, :domains
    get "/admin/notingen/domainler/ice-aktar", LegacyRedirectController, :domain_import
    get "/admin/notingen/domainler/:id", LegacyRedirectController, :domain

    live_session :require_authenticated_user,
      on_mount: [
        {EAnyPanelWeb.UserAuth, :require_authenticated_user},
        {EAnyPanelWeb.LocaleHook, :default},
        {EAnyPanelWeb.QuickSwitcherHook, :default}
      ] do
      live "/admin/notingen", HomeLive, :index
      live "/admin/notingen/n/:id", HomeLive, :edit
      live "/admin/notingen/hesap", ClaimLive, :new
      live "/admin/notingen/gelen", InboxLive, :index
      live "/admin/notingen/sunucular", SunucularLive, :index
      live "/admin/notingen/sunucular/:id", SunucularLive, :show
      live "/admin/notingen/deploy", DeployLive, :index
      live "/admin/notingen/dosyalar", NotesFilesLive, :index
      live "/admin/notingen/takvim", CalendarLive, :index
      live "/admin/notingen/isler", ActivitiesLive, :index
      live "/admin/notingen/indir", ApkDownloadLive, :index
      live "/admin/notingen/baglantilar", ConnectorsLive, :index
      live "/admin/notingen/botlar", BotsLive, :index
      live "/admin/notingen/moduller", ModulesLive, :index
      live "/admin/notingen/sunucu-ayrimi", NodeIsolationLive, :index
      live "/admin/notingen/akis", AkisLive, :index
      live "/admin/notingen/gelisim", SkillPathLive, :index
      live "/admin/notingen/gelisim/profil", SkillPathLive, :profile
      live "/admin/notingen/gelisim/idoller", SkillPathLive, :idols
      live "/admin/notingen/gelisim/lig", SkillPathLive, :league
      live "/admin/notingen/gelisim/antrenman", SkillPathLive, :workout
      live "/admin/notingen/gelisim/kutuphane", SkillPathLive, :library
      live "/admin/notingen/gelisim/hareket/:move_id", SkillPathLive, :move
      live "/admin/notingen/gelisim/kayit", SkillPathLive, :log
      live "/admin/notingen/gelisim/inceleme", SkillPathLive, :review
      live "/admin/notingen/gelisim/meydan", SkillPathLive, :challenge
      live "/admin/notingen/gelisim/beslenme", SkillPathLive, :nutrition
      live "/admin/notingen/gelisim/antrenor", CoachLive, :index
      live "/admin/notingen/gelisim/grup/:activity_slug", CoachLive, :index
      live "/admin/notingen/davet/:code", CoachLive, :invite
      live "/admin/notingen/kotalar", MembershipQuotasLive, :index
      live "/admin/notingen/deneme", TestWizardLive, :index
      live "/admin/notingen/deneme/:version", TestWizardLive, :show
      live "/admin/notingen/deneme/:version/:step_id", TestWizardLive, :step
      live "/admin/notingen/blog", BlogSettingsLive, :index
      live "/admin/notingen/kaynaklar", SourcesLive, :index
      get "/admin/notingen/kaynaklar/instagram", InstagramConnectController, :start
      get "/admin/notingen/kaynaklar/instagram/donus", InstagramConnectController, :callback
      live "/admin/notingen/blog/bildirimler", BlogAdminLive, :index
      live "/admin/feed", FeedLive, :index
      live "/admin/messages", MessagesLive, :index
      live "/admin/messages/:id", MessagesLive, :show
      live "/admin/match", MatchLive, :index
      live "/admin/approvals", ApprovalsLive, :index
      live "/admin/profile", ProfileLive, :index
      live "/admin/links/save", LinkSaveLive, :index
      live "/admin/passwords", PasswordsLive, :index
      live "/admin/api-tokens", ApiTokensLive, :index
    end

    live_session :require_registered_admin,
      on_mount: [
        {EAnyPanelWeb.UserAuth, :require_authenticated_user},
        {EAnyPanelWeb.UserAuth, :require_registered_admin},
        {EAnyPanelWeb.LocaleHook, :default},
        {EAnyPanelWeb.QuickSwitcherHook, :default}
      ] do
      live "/admin/dashboard", DashboardLive, :index
    end
  end

  scope "/", EAnyPanelWeb do
    pipe_through :api

    get "/healthz", NodeInfoController, :health
    get "/api/node/info", NodeInfoController, :info
  end

  scope "/api", EAnyPanelWeb do
    pipe_through :api_authenticated

    get "/notes", ApiController, :index_notes
    post "/notes", ApiController, :create_note
    get "/notes/:id", ApiController, :show_note

    get "/hub/notes", HubNotesApiController, :index
    post "/hub/notes", HubNotesApiController, :create
    get "/hub/notes/:id", HubNotesApiController, :show
    patch "/hub/notes/:id", HubNotesApiController, :update
    get "/hub/hashtags", HubNotesApiController, :hashtags

    get "/skill_path/nutrition", SkillPathNutritionApiController, :show
    post "/skill_path/nutrition/check", SkillPathNutritionApiController, :check
    post "/skill_path/nutrition/note", SkillPathNutritionApiController, :note

    get "/coach/roster", CoachApiController, :roster
    patch "/coach/roster", CoachApiController, :update_roster
    get "/coach/members", CoachApiController, :members
    post "/coach/members", CoachApiController, :create_member
    patch "/coach/members/:id", CoachApiController, :update_member
    get "/coach/assignments", CoachApiController, :assignments
    post "/coach/assignments", CoachApiController, :create_assignment
    patch "/coach/assignments/:id", CoachApiController, :update_assignment
    get "/coach/progress", CoachApiController, :progress
    get "/coach/invite/:code", CoachApiController, :invite
    post "/coach/invite/:code/join", CoachApiController, :join

    get "/links", ApiController, :index_links
    post "/links", ApiController, :create_link

    get "/reminders", ApiController, :index_reminders
    post "/reminders", ApiController, :create_reminder

    get "/shopping_items", ApiController, :index_shopping
    post "/shopping_items", ApiController, :create_shopping

    get "/prices", ApiController, :index_prices
    post "/prices", ApiController, :create_price
    get "/prices/:id", ApiController, :show_price
    post "/prices/:id/check", ApiController, :check_price

    post "/broker/http", BrokerController, :http

    post "/approvals", ApprovalsApiController, :create
    get "/approvals/:id", ApprovalsApiController, :show

    get "/activity/submissions", ActivitySubmissionApiController, :index
    post "/activity/submissions", ActivitySubmissionApiController, :create
    get "/activity/submissions/:id", ActivitySubmissionApiController, :show
    get "/activity/submissions/:id/media", ActivitySubmissionApiController, :media
    post "/activity/submissions/:id/request_ai", ActivitySubmissionApiController, :request_ai
    post "/activity/submissions/:id/review", ActivitySubmissionApiController, :review
  end

  scope "/api", EAnyPanelWeb do
    pipe_through :deploy_request_api

    post "/deploy/requests", DeployApiController, :create
    post "/deploy/requests/:id/approve", DeployApiController, :approve
    post "/deploy/requests/:id/reject", DeployApiController, :reject
  end

  scope "/api", EAnyPanelWeb do
    pipe_through :deployer_api

    post "/deploy/claim", DeployApiController, :claim
    post "/deploy/requests/:id/report", DeployApiController, :report
  end

  # Streamable HTTP probes: no standalone SSE / session store → 405 without auth.
  # (Authenticated GET that returned 401 made official SDK treat the transport as closed.)
  scope "/", EAnyPanelWeb do
    get "/mcp", MCPController, :sse_not_offered
    delete "/mcp", MCPController, :delete_session
  end

  # NOTINGEN MCP JSON-RPC for humans and AI clients (scoped Bearer token).
  scope "/", EAnyPanelWeb do
    pipe_through :mcp

    post "/mcp", MCPController, :handle
    get "/mcp/tools", MCPController, :tools
  end

  # Public blogs. Path form works on the main host before wildcard DNS.
  scope "/", EAnyPanelWeb do
    pipe_through :blog

    get "/:handle/rss.xml", BlogController, :rss,
      constraints: %{handle: ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/}

    get "/:handle/m/:token", BlogController, :media,
      constraints: %{handle: ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/}

    get "/:handle/report", BlogController, :report_form,
      constraints: %{handle: ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/}

    post "/:handle/report", BlogController, :report,
      constraints: %{handle: ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/}

    get "/:handle/:post_slug", BlogController, :show,
      constraints: %{
        handle: ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/,
        post_slug: ~r/^[a-z0-9](?:[a-z0-9-]{0,78}[a-z0-9])?(\.(txt|md))?$/
      }
  end

  # Path-mode tenant URLs: https://notingen.com/:slug (after all reserved routes).
  # An active blog handle is served here as the public blog.
  pipeline :public_path do
    plug EAnyPanelWeb.Plugs.BlogMarkdown
    plug :accepts, ["html", "text"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {EAnyPanelWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug EAnyPanelWeb.Plugs.HostTenant
    plug EAnyPanelWeb.Plugs.Locale
    plug EAnyPanelWeb.Plugs.ModuleGate
  end

  scope "/", EAnyPanelWeb do
    pipe_through :public_path

    get "/:tenant_slug", TenantPathController, :show,
      constraints: %{tenant_slug: ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?(\.(txt|md))?$/}
  end
end
