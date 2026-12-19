defmodule EAnyPanelWeb.OriginCheck do
  @moduledoc """
  Dynamic LiveView / websocket origin allowlist.

  Allows platform hosts, `*.notingen.com` tenant subdomains, and configured
  custom domains stored on tenants.
  """

  alias EAnyPanel.Tenants

  @doc "Used as Endpoint `check_origin: {EAnyPanelWeb.OriginCheck, :allowed?, []}`."
  def allowed?(%URI{host: host}) when is_binary(host) do
    Tenants.allowed_origin_host?(host)
  end

  def allowed?(_), do: false
end
