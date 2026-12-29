defmodule EAnyPanelWeb.Plugs.ModuleGate do
  @moduledoc """
  Sends a mapped module to the company node, or hides modules this
  process does not serve. Isolation settings stay on the local node.
  """

  import Plug.Conn
  import Phoenix.Controller

  alias EAnyPanel.Node

  def init(opts), do: opts

  def call(conn, _opts) do
    path = conn.request_path
    module_id = Node.module_for_path(path)
    user = conn.assigns[:current_user]
    remote = remote_url(user, path)

    cond do
      is_nil(module_id) ->
        conn

      is_binary(remote) ->
        conn
        |> redirect(external: remote)
        |> halt()

      Node.module_enabled?(module_id) ->
        conn

      json_request?(conn) ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "module_disabled", module: module_id})
        |> halt()

      true ->
        conn
        |> put_flash(:error, "Bu modül bu düğümde kapalı. Sunucu ve modül ayrımını kontrol edin.")
        |> redirect(to: Node.home_path())
        |> halt()
    end
  end

  defp remote_url(%{id: user_id}, path) when is_integer(user_id) do
    Node.remote_target(user_id, path)
  end

  defp remote_url(_, _), do: nil

  defp json_request?(conn) do
    conn.request_path |> to_string() |> String.starts_with?("/api/")
  end
end
