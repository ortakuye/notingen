defmodule EAnyPanelWeb.TenantPathController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Tenants

  @doc """
  Public path address `https://notingen.com/:slug` for tenants with `url_mode=path`.
  Logged-in owner goes to NOTINGEN; everyone else to login.
  """
  def show(conn, %{"tenant_slug" => slug} = params) do
    case EAnyPanel.Blog.get_public_site(slug) do
      %{} ->
        conn
        |> put_view(html: EAnyPanelWeb.BlogHTML)
        |> EAnyPanelWeb.BlogController.home(Map.put(params, "handle", slug))

      nil ->
        tenant_show(conn, slug)
    end
  end

  defp tenant_show(conn, slug) do
    case Tenants.get_path_tenant(slug) do
      nil ->
        conn
        |> put_status(:not_found)
        |> text("Not Found")

      tenant ->
        user_id = get_session(conn, :user_id)

        cond do
          is_integer(user_id) and user_id == tenant.owner_user_id ->
            redirect(conn, to: ~p"/admin/notingen")

          is_integer(user_id) ->
            redirect(conn, to: ~p"/admin/notingen")

          true ->
            conn
            |> put_session(:return_to, "/admin/notingen")
            |> redirect(to: ~p"/login")
        end
    end
  end
end
