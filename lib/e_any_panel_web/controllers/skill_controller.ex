defmodule EAnyPanelWeb.SkillController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.AgentGuide

  def show(conn, _params) do
    body = AgentGuide.skill_markdown()

    conn
    |> put_resp_content_type("text/markdown")
    |> send_resp(200, body)
  end

  def download(conn, _params) do
    body = AgentGuide.skill_markdown()

    conn
    |> put_resp_content_type("text/markdown")
    |> put_resp_header("content-disposition", "attachment; filename=\"SKILL.md\"")
    |> send_resp(200, body)
  end
end
