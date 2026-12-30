defmodule EAnyPanelWeb do
  @moduledoc """
  The entrypoint for defining your web interface, such
  as controllers, components, channels, and so on.

  This can be used in your application as:

      use EAnyPanelWeb, :controller
      use EAnyPanelWeb, :html

  The definitions below will be executed for every controller,
  component, etc, so keep them short and clean, focused
  on imports, uses and aliases.

  Do NOT define functions inside the quoted expressions
  below. Instead, define additional modules and import
  those modules here.
  """

  def static_paths,
    do: ~w(assets fonts images favicon.ico robots.txt manifest.webmanifest sw.js blog.js)

  def router do
    quote do
      use Phoenix.Router

      # Import common connection and controller functions to use in pipelines
      import Plug.Conn
      import Phoenix.Controller
      import Phoenix.LiveView.Router
    end
  end

  def channel do
    quote do
      use Phoenix.Channel
    end
  end

  def controller do
    quote do
      use Phoenix.Controller, formats: [:html, :json]

      use Gettext, backend: EAnyPanelWeb.Gettext
      import Plug.Conn

      unquote(verified_routes())
    end
  end

  def live_view do
    quote do
      use Phoenix.LiveView
      use Gettext, backend: EAnyPanelWeb.Gettext

      unquote(html_helpers())
    end
  end

  def live_component do
    quote do
      use Phoenix.LiveComponent
      use Gettext, backend: EAnyPanelWeb.Gettext

      unquote(html_helpers())
    end
  end

  def html do
    quote do
      use Phoenix.Component
      use Gettext, backend: EAnyPanelWeb.Gettext

      # Import convenience functions from controllers
      import Phoenix.Controller,
        only: [get_csrf_token: 0, view_module: 1, view_template: 1]

      # Include general helpers for rendering HTML
      unquote(html_helpers())
    end
  end

  defp html_helpers do
    quote do
      use Gettext, backend: EAnyPanelWeb.Gettext
      # HTML escaping functionality
      import Phoenix.HTML
      # Core UI components
      import EAnyPanelWeb.CoreComponents
      import EAnyPanelWeb.PersonalNav
      import EAnyPanelWeb.SloganChip, only: [chip: 1]
      import EAnyPanelWeb.ApprovalCard, only: [card: 1]

      # Common modules used in templates
      alias Phoenix.LiveView.JS
      alias EAnyPanelWeb.Layouts

      # Routes generation with the ~p sigil
      unquote(verified_routes())
    end
  end

  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: EAnyPanelWeb.Endpoint,
        router: EAnyPanelWeb.Router,
        statics: EAnyPanelWeb.static_paths()
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/live_view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
