defmodule EAnyPanel.Tenants do
  @moduledoc """
  NOTINGEN tenants (workspaces).

  Each user gets a primary tenant. Public address modes:
  - `subdomain` → `https://slug.notingen.com`
  - `path` → `https://notingen.com/slug`
  - `custom` → `https://custom-domain`
  """

  import Ecto.Query, warn: false

  alias EAnyPanel.Accounts.User
  alias EAnyPanel.Repo
  alias EAnyPanel.Tenants.Tenant

  @platform_hosts MapSet.new([
                    "notingen.com",
                    "www.notingen.com",
                    "panel.e-any.online",
                    "e-any.online",
                    "www.e-any.online",
                    "localhost",
                    "127.0.0.1"
                  ])

  def platform_host?(host) when is_binary(host) do
    host = String.downcase(host)

    MapSet.member?(@platform_hosts, host) or
      host == configured_endpoint_host() or
      host in self_host_hosts()
  end

  def platform_host?(_), do: false

  def get_tenant(id) when is_integer(id), do: Repo.get(Tenant, id)
  def get_tenant(_), do: nil

  def get_by_slug(slug) when is_binary(slug) do
    Repo.get_by(Tenant, slug: String.downcase(String.trim(slug)))
  end

  def get_by_slug(_), do: nil

  def get_path_tenant(slug) when is_binary(slug) do
    case get_by_slug(slug) do
      %Tenant{url_mode: "path"} = tenant -> tenant
      _ -> nil
    end
  end

  def get_path_tenant(_), do: nil

  def get_by_custom_domain(domain) when is_binary(domain) do
    case normalize_host(domain) do
      nil -> nil
      host -> Repo.get_by(Tenant, custom_domain: host)
    end
  end

  def get_by_custom_domain(_), do: nil

  def normalize_host(nil), do: nil
  def normalize_host(""), do: nil

  def normalize_host(domain) when is_binary(domain) do
    domain
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/^https?:\/\//, "")
    |> String.replace(~r/\/.*$/, "")
    |> String.trim_trailing(".")
    |> case do
      "" -> nil
      value -> value
    end
  end

  def primary_for_user(%User{id: user_id}), do: primary_for_user(user_id)

  def primary_for_user(user_id) when is_integer(user_id) do
    Repo.one(
      from t in Tenant,
        where: t.owner_user_id == ^user_id and t.primary == true,
        limit: 1
    )
  end

  def primary_for_user(_), do: nil

  def list_for_user(%User{id: user_id}), do: list_for_user(user_id)

  def list_for_user(user_id) when is_integer(user_id) do
    Repo.all(
      from t in Tenant, where: t.owner_user_id == ^user_id, order_by: [desc: t.primary, asc: t.id]
    )
  end

  def list_for_user(_), do: []

  @doc "Create or return the owner's primary NOTINGEN tenant."
  def ensure_primary_tenant!(%User{} = user, opts \\ []) do
    case primary_for_user(user) do
      %Tenant{} = tenant ->
        tenant

      nil ->
        attrs =
          %{
            name: Keyword.get(opts, :name) || default_name(user),
            slug: Keyword.get(opts, :slug) || unique_slug_for(user),
            url_mode: Keyword.get(opts, :url_mode, "subdomain"),
            custom_domain: Keyword.get(opts, :custom_domain),
            primary: true,
            owner_user_id: user.id
          }

        {:ok, tenant} = create_tenant(attrs)
        tenant
    end
  end

  def create_tenant(attrs) do
    %Tenant{}
    |> Tenant.changeset(attrs)
    |> Repo.insert()
  end

  def update_tenant_domains(%Tenant{} = tenant, attrs) do
    tenant
    |> Tenant.domain_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Resolve a tenant from an HTTP host.

  Order: custom domain → `slug.notingen.com` → nil (platform / unknown).
  """
  def resolve_host(host) when is_binary(host) do
    case normalize_host(host) do
      nil ->
        nil

      host ->
        cond do
          platform_host?(host) ->
            nil

          true ->
            case get_by_custom_domain(host) do
              %Tenant{} = tenant ->
                tenant

              nil ->
                case notingen_subdomain(host) do
                  nil -> nil
                  slug -> get_by_slug(slug)
                end
            end
        end
    end
  end

  def resolve_host(_), do: nil

  @doc "Whether a websocket / LiveView origin host is allowed."
  def allowed_origin_host?(host) when is_binary(host) do
    host = String.downcase(host)

    platform_host?(host) or
      not is_nil(notingen_subdomain(host)) or
      not is_nil(get_by_custom_domain(host))
  end

  def allowed_origin_host?(_), do: false

  def default_public_url(%Tenant{} = tenant) do
    case tenant.url_mode do
      "path" ->
        "https://notingen.com/#{tenant.slug}"

      "custom" when is_binary(tenant.custom_domain) and tenant.custom_domain != "" ->
        "https://#{tenant.custom_domain}"

      _ ->
        "https://#{tenant.slug}.notingen.com"
    end
  end

  def default_public_url(_), do: "https://notingen.com"

  @doc "Preview URL for a slug + mode (+ optional custom domain)."
  def preview_public_url(slug, mode, custom_domain \\ nil) do
    slug = slug |> to_string() |> String.trim() |> String.downcase()

    case normalize_url_mode(mode) do
      "path" when slug != "" ->
        "https://notingen.com/#{slug}"

      "custom" ->
        case normalize_host(custom_domain) do
          nil -> "https://ornek.com"
          host -> "https://#{host}"
        end

      _ when slug != "" ->
        "https://#{slug}.notingen.com"

      _ ->
        "https://xxxx.notingen.com"
    end
  end

  def slug_available?(slug, ignore_tenant_id \\ nil) do
    slug = slug |> to_string() |> String.trim() |> String.downcase()

    cond do
      slug == "" ->
        false

      slug in Tenant.reserved_slugs() ->
        false

      true ->
        case get_by_slug(slug) do
          nil -> true
          %Tenant{id: id} when id == ignore_tenant_id -> true
          _ -> false
        end
    end
  end

  defp normalize_url_mode(nil), do: "subdomain"

  defp normalize_url_mode(mode) when is_binary(mode) do
    mode = String.downcase(String.trim(mode))
    if mode in Tenant.url_modes(), do: mode, else: "subdomain"
  end

  defp normalize_url_mode(_), do: "subdomain"

  defp notingen_subdomain(host) do
    case String.split(host, ".") do
      [slug, "notingen", "com"]
      when slug not in ["www", "app", "api", "admin", "panel", "vault"] ->
        slug

      _ ->
        nil
    end
  end

  defp configured_endpoint_host do
    :e_any_panel
    |> Application.get_env(EAnyPanelWeb.Endpoint, [])
    |> Keyword.get(:url, [])
    |> Keyword.get(:host)
    |> case do
      host when is_binary(host) and host != "" -> String.downcase(host)
      _ -> nil
    end
  end

  defp self_host_hosts do
    :e_any_panel
    |> Application.get_env(:self_host_hosts, [])
    |> List.wrap()
    |> Enum.map(&String.downcase(to_string(&1)))
  end

  defp default_name(%User{} = user) do
    EAnyPanel.Accounts.display_label(user)
  end

  defp default_name(_), do: "NOTINGEN"

  defp unique_slug_for(%User{} = user) do
    source =
      if user.guest do
        EAnyPanel.Accounts.display_label(user)
      else
        user.email
        |> to_string()
        |> String.split("@")
        |> List.first()
        |> to_string()
      end

    base =
      source
      |> slugify()
      |> case do
        "" -> "tenant-#{user.id}"
        slug -> String.slice(slug, 0, 40)
      end

    base = if base in Tenant.reserved_slugs(), do: "tenant-#{user.id}", else: base
    ensure_unique_slug(base, user.id)
  end

  defp slugify(value) do
    value
    |> to_string()
    |> String.downcase()
    |> String.replace("ğ", "g")
    |> String.replace("ü", "u")
    |> String.replace("ş", "s")
    |> String.replace("ı", "i")
    |> String.replace("ö", "o")
    |> String.replace("ç", "c")
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  defp ensure_unique_slug(base, user_id, attempt \\ 0) do
    candidate =
      cond do
        attempt == 0 -> base
        attempt < 20 -> "#{base}-#{attempt}"
        true -> "#{base}-#{user_id}"
      end

    case get_by_slug(candidate) do
      nil -> candidate
      _ -> ensure_unique_slug(base, user_id, attempt + 1)
    end
  end
end
