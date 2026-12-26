defmodule EAnyPanelWeb.CoachApiController do
  @moduledoc """
  Token API for activity-agnostic coach/group notebooks.
  Default activity_slug is futbol.
  """

  use EAnyPanelWeb, :controller

  alias EAnyPanel.Coach

  def roster(conn, params) do
    case Coach.ensure_roster(user_id(conn), activity(params), track(params)) do
      {:ok, roster} -> json(conn, %{roster: Coach.roster_map(roster)})
      {:error, reason} -> error(conn, reason)
    end
  end

  def update_roster(conn, params) do
    case Coach.update_roster(user_id(conn), params, activity(params), track(params)) do
      {:ok, roster} -> json(conn, %{roster: Coach.roster_map(roster)})
      {:error, reason} -> error(conn, reason)
    end
  end

  def members(conn, params) do
    case Coach.list_members(user_id(conn), activity(params), track(params)) do
      {:ok, members} -> json(conn, %{members: members})
      {:error, reason} -> error(conn, reason)
    end
  end

  def create_member(conn, params) do
    result =
      if paste?(params) do
        Coach.add_members_paste(
          user_id(conn),
          params["paste"] || params["text"],
          activity(params),
          track(params)
        )
      else
        Coach.add_member(user_id(conn), params, activity(params), track(params))
      end

    case result do
      {:ok, payload} -> conn |> put_status(:created) |> json(wrap_member(payload))
      {:error, reason} -> error(conn, reason)
    end
  end

  def update_member(conn, %{"id" => id} = params) do
    case Coach.update_member(user_id(conn), id, params) do
      {:ok, member} -> json(conn, %{member: member})
      {:error, reason} -> error(conn, reason)
    end
  end

  def assignments(conn, params) do
    case Coach.list_assignments(user_id(conn), activity(params), track(params),
           filter: params["filter"] || "all"
         ) do
      {:ok, batches} -> json(conn, %{batches: batches})
      {:error, reason} -> error(conn, reason)
    end
  end

  def create_assignment(conn, params) do
    case Coach.give_assignment(user_id(conn), params, activity(params), track(params)) do
      {:ok, batch} -> conn |> put_status(:created) |> json(%{batch: batch})
      {:error, reason} -> error(conn, reason)
    end
  end

  def update_assignment(conn, %{"id" => id} = params) do
    case Coach.update_assignment_status(user_id(conn), id, params) do
      {:ok, assignment} -> json(conn, %{assignment: assignment})
      {:error, reason} -> error(conn, reason)
    end
  end

  def progress(conn, params) do
    case Coach.progress(user_id(conn), activity(params), track(params)) do
      {:ok, payload} -> json(conn, payload)
      {:error, reason} -> error(conn, reason)
    end
  end

  def invite(conn, %{"code" => code}) do
    case Coach.invite_preview(code) do
      {:ok, payload} -> json(conn, payload)
      {:error, reason} -> error(conn, reason)
    end
  end

  def join(conn, %{"code" => code} = params) do
    case Coach.join_invite(user_id(conn), code, params) do
      {:ok, payload} -> json(conn, payload)
      {:error, reason} -> error(conn, reason)
    end
  end

  defp user_id(conn), do: conn.assigns.current_user.id
  defp activity(params), do: params["activity_slug"] || params["activity"] || "futbol"
  defp track(params), do: params["track_slug"] || params["track"] || ""

  defp paste?(params) do
    text = params["paste"] || params["text"]
    is_binary(text) and String.trim(text) != "" and is_nil(params["name"])
  end

  defp wrap_member(%{members: _} = payload), do: payload
  defp wrap_member(member), do: %{member: member}

  defp error(conn, :capability_disabled) do
    conn |> put_status(:forbidden) |> json(%{error: "capability_disabled"})
  end

  defp error(conn, :not_found), do: conn |> put_status(:not_found) |> json(%{error: "not_found"})
  defp error(conn, :forbidden), do: conn |> put_status(:forbidden) |> json(%{error: "forbidden"})

  defp error(conn, :empty),
    do: conn |> put_status(:unprocessable_entity) |> json(%{error: "empty"})

  defp error(conn, :no_members) do
    conn |> put_status(:unprocessable_entity) |> json(%{error: "no_members"})
  end

  defp error(conn, %Ecto.Changeset{} = changeset) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{errors: Ecto.Changeset.traverse_errors(changeset, fn {msg, _} -> msg end)})
  end

  defp error(conn, reason) do
    conn |> put_status(:unprocessable_entity) |> json(%{error: to_string(reason)})
  end
end
