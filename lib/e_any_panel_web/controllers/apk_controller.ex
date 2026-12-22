defmodule EAnyPanelWeb.ApkController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.MobileReleases

  @apk_type "application/vnd.android.package-archive"

  def download(conn, _params) do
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
    meta = MobileReleases.android_latest()
    path = MobileReleases.android_apk_path(meta)
    release_url = MobileReleases.android_release_url(meta)

    cond do
      File.regular?(path) and File.stat!(path).size > 0 ->
        serve_file(conn, meta, path)

      is_binary(release_url) ->
        redirect(conn, external: release_url)

      true ->
        conn
        |> put_status(:not_found)
        |> text("APK henüz sunucuya yerleştirilmedi.")
    end
  end

  defp serve_file(conn, meta, path) do
    %File.Stat{size: size} = File.stat!(path)

    conn
    |> put_resp_content_type(@apk_type)
    |> put_resp_header(
      "content-disposition",
      ~s(attachment; filename="#{meta.filename}")
    )
    |> put_resp_header("content-length", Integer.to_string(size))
    |> put_resp_header("x-notingen-apk-version", meta.version)
    |> put_resp_header("x-notingen-apk-sha256", meta.sha256)
    |> send_file(200, path)
  end
end
