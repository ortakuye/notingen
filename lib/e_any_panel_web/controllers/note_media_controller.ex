defmodule EAnyPanelWeb.NoteMediaController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Blog.Media
  alias EAnyPanel.Hub

  def create(conn, %{"id" => id} = params) do
    user = conn.assigns.current_user
    note = Hub.get(user.id, id)

    with %{} <- note,
         %Plug.Upload{} = upload <- params["file"],
         {:ok, bytes} <- File.read(upload.path),
         {:ok, media} <-
           Media.store(user.id, note.id, upload.filename, bytes,
             content_type: upload.content_type
           ) do
      json(conn, %{
        token: media.token,
        kind: media.kind,
        url: "/admin/notingen/medya/#{media.token}",
        markdown: "![#{media.original_filename || "foto"}](notingen-media:#{media.token})"
      })
    else
      nil ->
        conn |> put_status(:not_found) |> json(%{error: "not_found"})

      {:error, reason} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: to_string(reason)})

      _ ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: "invalid"})
    end
  end

  def show(conn, %{"token" => token}) do
    user = conn.assigns.current_user

    case Media.get_by_token(token) do
      %{user_id: user_id} = media when user_id == user.id ->
        case Media.abs_path(user.id, media.relpath) do
          nil ->
            send_resp(conn, 404, "Not Found")

          path ->
            conn
            |> put_resp_header("cache-control", "private, no-store")
            |> put_resp_content_type(Media.safe_content_type(media.content_type))
            |> send_file(200, path)
        end

      _ ->
        send_resp(conn, 404, "Not Found")
    end
  end
end
