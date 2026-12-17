defmodule EAnyPanel.Tenants do
  @moduledoc """
  NOTINGEN tenants (workspaces).

  Each user gets a primary tenant. Optional `custom_domain` binds a host
  (e.g. panel.e-any.online) to that tenant. Subdomains of notingen.com use `slug`.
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
    MapSet.member?(@platform_hosts, String.downcase(host))
  end

  def platform_host?(_), do: false

  def get_tenant(id) when is_integer(id), do: Repo.get(Tenant, id)
  def get_tenant(_), do: nil

  def get_by_slug(slug) when is_binary(slug) do
    Repo.get_by(Tenant, slug: String.downcase(String.trim(slug)))
  end

  def get_by_slug(_), do: nil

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
  def ensure_primary_tenant!(%User{} = user) do
    case primary_for_user(user) do
      %Tenant{} = tenant ->
        tenant

      nil ->
        {:ok, tenant} =
          create_tenant(%{
            name: default_name(user),
            slug: unique_slug_for(user),
            primary: true,
            owner_user_id: user.id
          })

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

  def default_public_url(%Tenant{custom_domain: domain})
      when is_binary(domain) and domain != "" do
    "https://#{domain}"
  end

  def default_public_url(%Tenant{slug: slug}) when is_binary(slug) do
    "https://#{slug}.notingen.com"
  end

  def default_public_url(_), do: "https://notingen.com"

  defp notingen_subdomain(host) do
    case String.split(host, ".") do
      [slug, "notingen", "com"] when slug not in ["www", "app", "api", "admin", "panel"] ->
        slug

      _ ->
        nil
    end
  end

  defp default_name(%User{email: email}) when is_binary(email) do
    email
    |> String.split("@")
    |> List.first()
    |> to_string()
    |> String.replace(~r/[^a-zA-Z0-9]+/, " ")
    |> String.trim()
    |> case do
      "" -> "NOTINGEN"
      name -> String.slice(name, 0, 80)
    end
  end

  defp default_name(_), do: "NOTINGEN"

  defp unique_slug_for(%User{} = user) do
    base =
      user.email
      |> to_string()
      |> String.split("@")
      |> List.first()
      |> to_string()
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")
      |> case do
        "" -> "tenant-#{user.id}"
        slug -> String.slice(slug, 0, 40)
      end

    base = if base in ~w(www app api admin panel), do: "tenant-#{user.id}", else: base
    ensure_unique_slug(base, user.id)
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
