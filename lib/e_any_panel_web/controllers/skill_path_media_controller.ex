defmodule EAnyPanelWeb.SkillPathMediaController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.SkillPath

  def show(conn, %{"id" => id}) do
    user = conn.assigns.current_user

    with {int, ""} <- Integer.parse(to_string(id)),
         %{} = attempt <- SkillPath.get_attempt(int),
         true <- SkillPath.can_view_attempt?(user.id, attempt),
         {:ok, path, content_type} <- SkillPath.attempt_media_file(attempt) do
      conn
      |> put_resp_content_type(content_type)
      |> put_resp_header("content-disposition", "inline")
      |> send_file(200, path)
    else
      _ ->
        conn
        |> put_flash(:error, "Bu kayıt yalnızca sporcu ve onaylı inceleyici içindir.")
        |> redirect(to: ~p"/admin/notingen/gelisim")
    end
  end
end
