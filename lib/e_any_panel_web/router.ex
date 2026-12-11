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
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :api_authenticated do
    plug :accepts, ["json"]
    plug EAnyPanelWeb.ApiTokenAuth
  end

  pipeline :auth_required do
    plug :fetch_current_user
    plug :require_authenticated_user
  end

  pipeline :auth_redirect do
    plug :fetch_current_user
    plug :redirect_if_user_is_authenticated
  end

  scope "/", EAnyPanelWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/p/:slug", PublicNoteController, :show
  end

  # Session mutation happens in a controller (websockets cannot write the Plug
  # session). The LiveView posts here with a signed token.
  scope "/", EAnyPanelWeb do
    pipe_through :browser

    get "/session/create", SessionController, :create
    delete "/logout", SessionController, :delete
  end

  # Public, redirect-if-authenticated routes (login screen).
  scope "/", EAnyPanelWeb do
    pipe_through [:browser, :auth_redirect]

    live_session :redirect_if_user_is_authenticated,
      on_mount: [{EAnyPanelWeb.UserAuth, :redirect_if_user_is_authenticated}] do
      live "/login", SessionLive, :new
      live "/login/totp", SessionLive, :totp
    end
  end

  # Authenticated routes. Hub stays admin-only inside HubLive.
  scope "/", EAnyPanelWeb do
    pipe_through [:browser, :auth_required]

    get "/admin/documents/:id/download", DocumentController, :download
    get "/admin/bookmarks/export", BookmarkController, :export

    live_session :require_authenticated_user,
      on_mount: [
        {EAnyPanelWeb.UserAuth, :require_authenticated_user},
        {EAnyPanelWeb.QuickSwitcherHook, :default}
      ] do
      live "/admin/notingen", HomeLive, :index
      live "/admin/notingen/n/:id", HomeLive, :edit
      live "/admin/notingen/alan", HubLive, :index
      live "/admin/feed", FeedLive, :index
      live "/admin/messages", MessagesLive, :index
      live "/admin/messages/:id", MessagesLive, :show
      live "/admin/lists", ListsLive, :index
      live "/admin/match", MatchLive, :index
      live "/admin/approvals", ApprovalsLive, :index
      live "/admin/profile", ProfileLive, :index
      live "/admin/documents", DocumentsLive, :index
      live "/admin/bookmarks", BookmarksLive, :index
      live "/admin/links/save", LinkSaveLive, :index
      live "/admin/reminders", RemindersLive, :index
      live "/admin/shopping", ShoppingLive, :index
      live "/admin/prices", PricesLive, :index
      live "/admin/passwords", PasswordsLive, :index
      live "/admin/api-tokens", ApiTokensLive, :index
      live "/admin", DashboardLive, :index
      live "/admin/dashboard", DashboardLive, :index
    end
  end

  scope "/api", EAnyPanelWeb do
    pipe_through :api_authenticated

    get "/notes", ApiController, :index_notes
    post "/notes", ApiController, :create_note
    get "/notes/:id", ApiController, :show_note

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
  end

  # NOTINGEN MCP JSON-RPC for humans and AI clients (scoped Bearer token).
  scope "/", EAnyPanelWeb do
    pipe_through :api_authenticated

    post "/mcp", MCPController, :handle
    get "/mcp/tools", MCPController, :tools
  end
end
