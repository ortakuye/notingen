defmodule EAnyPanelWeb.SkillPathMediaController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.SkillPath
  alias EAnyPanel.SkillPath.Media

  def show(conn, %{"id" => id}) do
    user = conn.assigns.current_user

    with {int, ""} <- Integer.parse(to_string(id)),
         %{} = attempt <- SkillPath.get_attempt(int),
         true <- SkillPath.can_view_attempt?(user.id, attempt),
         rel when is_binary(rel) <- attempt.video_relpath,
         path when is_binary(path) <- Media.abs_path(attempt.user_id, rel),
         true <- File.exists?(path) do
      send_file(conn, 200, path)
    else
      _ ->
        conn
        |> put_flash(:error, "Bu kayıt yalnızca sporcu ve onaylı inceleyici içindir.")
        |> redirect(to: ~p"/admin/notingen/gelisim")
    end
  end
end
