defmodule EAnyPanelWeb.LegacyRedirectController do
  @moduledoc """
  Legacy personal-toolkit routes → NOTINGEN views.
  Tables stay; UI is NOTINGEN-only (WhatsApp-simple).
  """

  use EAnyPanelWeb, :controller

  def admin_home(conn, _params) do
    user = conn.assigns.current_user

    if EAnyPanel.Accounts.personal_workspace?(user) do
      redirect(conn, to: EAnyPanel.Node.home_path())
    else
      redirect(conn, to: ~p"/admin/dashboard")
    end
  end

  def shopping(conn, _params), do: redirect(conn, to: ~p"/admin/notingen")
  def reminders(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=reminders")
  def lists(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=reminders")
  def bookmarks(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=links")
  def documents(conn, _params), do: redirect(conn, to: ~p"/admin/notingen")
  def alan(conn, _params), do: redirect(conn, to: ~p"/admin/notingen")
  def domains(conn, _params), do: redirect(conn, to: ~p"/admin/notingen?view=domains")

  def domain_import(conn, _params),
    do: redirect(conn, to: ~p"/admin/notingen?#{%{view: "domains", ice: "1"}}")

  def domain(conn, %{"id" => id}) do
    user = conn.assigns.current_user

    case EAnyPanel.Domains.get(user.id, id) do
      %{note_id: note_id} when is_integer(note_id) ->
        redirect(conn, to: ~p"/admin/notingen/n/#{note_id}")

      _ ->
        redirect(conn, to: ~p"/admin/notingen?view=domains")
    end
  end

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
