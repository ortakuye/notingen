defmodule EAnyPanelWeb.CoachInviteController do
  use EAnyPanelWeb, :controller

  def enter(conn, %{"code" => code}) do
    dest = "/admin/notingen/davet/#{URI.encode(code)}"

    case get_session(conn, :user_id) do
      user_id when is_integer(user_id) ->
        redirect(conn, to: dest)

      _ ->
        redirect(conn, to: "/session/guest?next=#{URI.encode_www_form(dest)}")
    end
  end
end
