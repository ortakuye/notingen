defmodule EAnyPanelWeb.PersonalNav do
  @moduledoc """
  Compatibility toolkit wrapper. New pages use MobileShell; older toolkit pages
  keep working with the same bottom tabs / desktop menu.
  """

  use Phoenix.Component
  use EAnyPanelWeb, :verified_routes

  attr :flash, :map, required: true
  attr :scope, :map, required: true
  attr :current, :string, required: true
  attr :title, :string, required: true
  slot :inner_block, required: true
  slot :actions

  def toolkit(assigns) do
    current =
      case assigns.current do
        "bookmarks" -> "links"
        "link-save" -> "links"
        "shopping" -> "lists"
        "reminders" -> "lists"
        other -> other
      end

    assigns = assign(assigns, :nav_current, current)

    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@scope}
      current={@nav_current}
      title={@title}
      show_fab={false}
    >
      <:actions>{render_slot(@actions)}</:actions>
      {render_slot(@inner_block)}
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  attr :current, :string, default: nil

  def personal_nav(assigns) do
    ~H"""
    <div class="md:hidden"></div>
    """
  end

  attr :current, :string, default: nil

  def desktop_nav(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.desktop_nav current={@current} />
    """
  end
end
