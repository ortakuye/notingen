defmodule EAnyPanelWeb.ActivitySubmissionApiController do
  @moduledoc """
  Token API for activity-agnostic drill submissions.
  Works for futbol, fitness, yoga, satranc and later Gelişim Yolu packs.
  """

  use EAnyPanelWeb, :controller

  alias EAnyPanel.SkillPath

  def index(conn, params) do
    user = current_user(conn)

    with :ok <- SkillPath.require_enabled(user.id) do
      rows =
        SkillPath.list_attempts(user.id,
          status: params["status"] || "open",
          activity_slug: params["activity"] || params["activity_slug"] || params["pack_id"]
        )

      json(conn, %{submissions: Enum.map(rows, &SkillPath.attempt_json/1)})
    else
      {:error, reason} -> error(conn, reason)
    end
  end

  def show(conn, %{"id" => id}) do
    user = current_user(conn)

    with :ok <- SkillPath.require_enabled(user.id),
         %{} = attempt <- SkillPath.get_attempt(id),
         true <- SkillPath.can_view_attempt?(user.id, attempt) do
      json(conn, %{submission: SkillPath.attempt_json(attempt)})
    else
      false -> error(conn, :forbidden)
      nil -> error(conn, :not_found)
      {:error, reason} -> error(conn, reason)
    end
  end

  def create(conn, params) do
    user = current_user(conn)
    activity = params["activity_slug"] || params["activity"] || params["pack_id"] || "futbol"
    drill_id = params["drill_id"] || params["move_id"] || params["node_id"]

    attrs =
      params
      |> Map.take(["youtube_url", "video_url", "player_note", "note", "node_id"])
      |> maybe_put_upload(params)

    case SkillPath.submit_attempt(user.id, drill_id, attrs, activity) do
      {:ok, attempt} ->
        conn |> put_status(:created) |> json(%{submission: SkillPath.attempt_json(attempt)})

      {:error, reason} ->
        error(conn, reason)
    end
  end

  def request_ai(conn, %{"id" => id}) do
    user = current_user(conn)

    case SkillPath.request_ai_review(user.id, id) do
      {:ok, attempt} -> json(conn, %{submission: SkillPath.attempt_json(attempt)})
      {:error, reason} -> error(conn, reason)
    end
  end

  def review(conn, %{"id" => id} = params) do
    user = current_user(conn)

    attrs = %{
      "decision" => params["decision"],
      "stars" => params["stars"],
      "feedback" => params["feedback"],
      "reviewer_role" => params["reviewer_role"] || params["role"],
      "reviewer_kind" => params["reviewer_kind"] || params["reviewer_type"],
      "reviewer_name" => params["reviewer_name"]
    }

    case SkillPath.review_attempt(user.id, id, params["decision"], attrs) do
      {:ok, attempt} -> json(conn, %{submission: SkillPath.attempt_json(attempt)})
      {:error, reason} -> error(conn, reason)
    end
  end

  def media(conn, %{"id" => id}) do
    user = current_user(conn)

    with %{} = attempt <- SkillPath.get_attempt(id),
         true <- SkillPath.can_view_attempt?(user.id, attempt),
         {:ok, path, content_type} <- SkillPath.attempt_media_file(attempt) do
      conn
      |> put_resp_content_type(content_type)
      |> put_resp_header("content-disposition", "inline")
      |> send_file(200, path)
    else
      _ -> error(conn, :not_found)
    end
  end

  defp maybe_put_upload(attrs, %{"file_base64" => b64} = params) when is_binary(b64) do
    case Base.decode64(b64) do
      {:ok, bytes} ->
        attrs
        |> Map.put("bytes", bytes)
        |> Map.put("filename", params["filename"] || "upload.mp4")
        |> Map.put("content_type", params["content_type"])

      :error ->
        attrs
    end
  end

  defp maybe_put_upload(attrs, _), do: attrs

  defp current_user(conn), do: conn.assigns.current_user

  defp error(conn, :forbidden), do: conn |> put_status(:forbidden) |> json(%{error: "forbidden"})
  defp error(conn, :not_found), do: conn |> put_status(:not_found) |> json(%{error: "not_found"})

  defp error(conn, reason) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: error_text(reason)})
  end

  defp error_text(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp error_text(%Ecto.Changeset{}), do: "invalid_request"
  defp error_text(_), do: "error"
end
