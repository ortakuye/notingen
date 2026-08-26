defmodule EAnyPanelWeb.PageController do
  use EAnyPanelWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
