defmodule EAnyPanelWeb.NodeInfoController do
  use EAnyPanelWeb, :controller

  def info(conn, _params) do
    json(conn, EAnyPanel.Node.info())
  end

  def health(conn, _params) do
    json(conn, EAnyPanel.Node.health())
  end
end
