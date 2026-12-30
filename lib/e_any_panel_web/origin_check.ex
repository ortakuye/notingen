defmodule EAnyPanelWeb.OriginCheck do
  @moduledoc """
  Dynamic LiveView / websocket origin allowlist.

  Allows platform hosts, `*.notingen.com` tenant subdomains, and configured
  custom domains stored on tenants.
  """

  alias EAnyPanel.Tenants

  @doc "Used as Endpoint `check_origin: {EAnyPanelWeb.OriginCheck, :allowed?, []}`."
  def allowed?(%URI{host: host}) when is_binary(host) do
    host = String.downcase(host)

    cond do
      blog_origin?(host) -> false
      true -> Tenants.allowed_origin_host?(host)
    end
  end

  def allowed?(_), do: false

  defp blog_origin?(host) do
    main = EAnyPanel.Blog.main_host()

    cond do
      not is_nil(EAnyPanel.Blog.get_site_by_domain(host)) ->
        true

      String.ends_with?(host, "." <> main) ->
        slug = String.replace_suffix(host, "." <> main, "")
        not String.contains?(slug, ".") and not is_nil(EAnyPanel.Blog.get_public_site(slug))

      true ->
        false
    end
  end
end
