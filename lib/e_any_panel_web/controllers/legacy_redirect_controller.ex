defmodule EAnyPanelWeb.LegacyRedirectController do
  @moduledoc """
  Legacy personal-toolkit routes → NOTINGEN views.
  Tables stay; UI is NOTINGEN-only (WhatsApp-simple).
  """

  use EAnyPanelWeb, :controller

  def admin_home(conn, _params) do
    user = conn.assigns.current_user

    if user.role == "admin" do
      redirect(conn, to: ~p"/admin/notingen")
    else
      redirect(conn, to: ~p"/admin/dashboard")
    end
  end

  def shopping(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=shopping")
  def reminders(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=todos")
  def lists(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=todos")
  def bookmarks(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=links")
  def documents(conn, _params), do: redirect(conn, to: ~p"/admin/notingen")
  def alan(conn, _params), do: redirect(conn, to: ~p"/admin/notingen")

  def prices(conn, params) do
    q =
      params
      |> Map.take(["url", "title"])
      |> Enum.reject(fn {_, v} -> is_nil(v) or v == "" end)
      |> Map.new()
      |> Map.put("view", "prices")

    redirect(conn, to: ~p"/admin/notingen?#{q}")
  end
end
