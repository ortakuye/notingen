defmodule EAnyPanelWeb.Plugs.HostTenant do
  @moduledoc """
  Resolves `conn.host` to a NOTINGEN tenant and assigns `:current_tenant`.

  Platform hosts (notingen.com, …) leave tenant nil;
  authenticated LiveViews fall back to the user's primary tenant.
  Path-mode tenants use `/:slug` on the platform host (see TenantPathController).
  """

  import Plug.Conn

  alias EAnyPanel.Tenants

  def init(opts), do: opts

  def call(conn, _opts) do
    tenant = Tenants.resolve_host(conn.host)
    assign(conn, :current_tenant, tenant)
  end
end
