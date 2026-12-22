defmodule EAnyPanelWeb.DesktopController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.DesktopReleases

  @nsis_type "application/octet-stream"

  def download_windows(conn, _params) do
    case conn.assigns[:current_user] do
      user when is_map(user) ->
        if EAnyPanel.Accounts.personal_workspace?(user) do
          serve_latest(conn)
        else
          conn
          |> put_status(:forbidden)
          |> text("Forbidden")
        end

      _ ->
        conn
        |> put_flash(:error, "Giriş gerekli.")
        |> redirect(to: ~p"/login")
    end
  end

  defp serve_latest(conn) do
    meta = DesktopReleases.windows_latest()
    path = DesktopReleases.windows_installer_path(meta)

    cond do
      not File.regular?(path) ->
        conn
        |> put_status(:not_found)
        |> text("Windows kurulum dosyası henüz sunucuya yerleştirilmedi.")

      true ->
        %File.Stat{size: size} = File.stat!(path)

        conn
        |> put_resp_content_type(@nsis_type)
        |> put_resp_header(
          "content-disposition",
          ~s(attachment; filename="#{meta.filename}")
        )
        |> put_resp_header("content-length", Integer.to_string(size))
        |> put_resp_header("x-notingen-windows-version", meta.version)
        |> put_resp_header("x-notingen-windows-sha256", meta.sha256)
        |> send_file(200, path)
    end
  end
end
