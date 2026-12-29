defmodule EAnyPanelWeb.HubNotesApiController do
  @moduledoc """
  Token API for hub notes (the Notlar list). Existing `/api/notes` stays
  on Documents and is not changed.
  """

  use EAnyPanelWeb, :controller

  alias EAnyPanel.Cards

  def index(conn, params) do
    notes =
      Cards.list(current_user(conn).id,
        q: params["q"] || params["query"] || "",
        tag: params["tag"] || params["hashtag"] || ""
      )

    json(conn, %{notes: notes})
  end

  def show(conn, %{"id" => id}) do
    case Cards.read(current_user(conn).id, id) do
      {:ok, note} -> json(conn, %{note: note})
      {:error, _} -> not_found(conn)
    end
  end

  def create(conn, params) do
    attrs = %{
      "title" => params["title"] || "Not",
      "body" => params["body"] || "",
      "tags" => params["tags"] || params["hashtags"] || ""
    }

    case Cards.create(current_user(conn).id, attrs, %{
           "actor" => "api",
           "tool" => "hub_note_create"
         }) do
      {:ok, note} ->
        conn |> put_status(:created) |> json(%{note: note})

      {:error, %Ecto.Changeset{} = changeset} ->
        unprocessable(conn, changeset)

      {:error, reason} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: reason})
    end
  end

  def update(conn, %{"id" => id} = params) do
    attrs =
      %{}
      |> maybe_put("title", params["title"])
      |> maybe_put("body", params["body"])
      |> maybe_put("tags", params["tags"] || params["hashtags"])

    case Cards.update(current_user(conn).id, id, attrs, %{
           "actor" => "api",
           "tool" => "hub_note_update"
         }) do
      {:ok, note} ->
        json(conn, %{note: note})

      {:error, :not_found} ->
        not_found(conn)

      {:error, %Ecto.Changeset{} = changeset} ->
        unprocessable(conn, changeset)

      {:error, reason} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: inspect(reason)})
    end
  end

  def hashtags(conn, _params) do
    {:ok, payload} = Cards.hashtags(current_user(conn).id)
    json(conn, payload)
  end

  defp current_user(conn), do: conn.assigns.current_user

  defp not_found(conn) do
    conn |> put_status(:not_found) |> json(%{error: "not_found"})
  end

  defp unprocessable(conn, changeset) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{errors: Ecto.Changeset.traverse_errors(changeset, fn {msg, _} -> msg end)})
  end

  defp maybe_put(map, _k, nil), do: map
  defp maybe_put(map, k, v), do: Map.put(map, k, v)
end
