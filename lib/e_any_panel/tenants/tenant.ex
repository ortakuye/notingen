defmodule EAnyPanel.Tenants.Tenant do
  use Ecto.Schema
  import Ecto.Changeset

  alias EAnyPanel.Accounts.User

  @url_modes ~w(subdomain path custom)

  schema "tenants" do
    field :name, :string
    field :slug, :string
    field :custom_domain, :string
    field :url_mode, :string, default: "subdomain"
    field :primary, :boolean, default: true

    belongs_to :owner, User, foreign_key: :owner_user_id

    timestamps(type: :utc_datetime)
  end

  def url_modes, do: @url_modes

  @slug_format ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/
  @domain_format ~r/^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,}$/

  def changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [:name, :slug, :custom_domain, :url_mode, :primary, :owner_user_id])
    |> update_change(:name, &trim_or_nil/1)
    |> update_change(:slug, &normalize_slug/1)
    |> update_change(:custom_domain, &normalize_domain/1)
    |> update_change(:url_mode, &normalize_url_mode/1)
    |> maybe_default_url_mode()
    |> validate_required([:name, :slug, :owner_user_id, :url_mode])
    |> validate_length(:name, min: 2, max: 80)
    |> validate_length(:slug, min: 2, max: 48)
    |> validate_format(:slug, @slug_format,
      message: "küçük harf, rakam ve tire kullanın (ör. koksan)"
    )
    |> validate_exclusion(:slug, reserved_slugs(), message: "bu slug ayrılmış")
    |> validate_inclusion(:url_mode, @url_modes)
    |> maybe_validate_domain()
    |> maybe_require_custom_domain()
    |> unique_constraint(:slug)
    |> unique_constraint(:custom_domain)
    |> unique_constraint(:owner_user_id, name: :tenants_owner_primary_index)
    |> foreign_key_constraint(:owner_user_id)
  end

  def domain_changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [:name, :slug, :custom_domain, :url_mode])
    |> update_change(:name, &trim_or_nil/1)
    |> update_change(:slug, &normalize_slug/1)
    |> update_change(:custom_domain, &normalize_domain/1)
    |> update_change(:url_mode, &normalize_url_mode/1)
    |> maybe_default_url_mode()
    |> validate_required([:name, :slug, :url_mode])
    |> validate_length(:name, min: 2, max: 80)
    |> validate_length(:slug, min: 2, max: 48)
    |> validate_format(:slug, @slug_format,
      message: "küçük harf, rakam ve tire kullanın (ör. koksan)"
    )
    |> validate_exclusion(:slug, reserved_slugs(), message: "bu slug ayrılmış")
    |> validate_inclusion(:url_mode, @url_modes)
    |> maybe_validate_domain()
    |> maybe_require_custom_domain()
    |> unique_constraint(:slug)
    |> unique_constraint(:custom_domain)
  end

  defp maybe_default_url_mode(changeset) do
    case get_field(changeset, :url_mode) do
      nil -> put_change(changeset, :url_mode, "subdomain")
      _ -> changeset
    end
  end

  defp maybe_require_custom_domain(changeset) do
    if get_field(changeset, :url_mode) == "custom" and
         get_field(changeset, :custom_domain) in [nil, ""] do
      add_error(changeset, :custom_domain, "özel domain gerekli")
    else
      changeset
    end
  end

  defp maybe_validate_domain(changeset) do
    case get_field(changeset, :custom_domain) do
      nil ->
        changeset

      domain ->
        changeset
        |> validate_format(:custom_domain, @domain_format, message: "geçerli bir alan adı girin")
        |> validate_exclusion(:custom_domain, reserved_domains(),
          message: "platform alan adı kullanılamaz"
        )
        |> then(fn cs ->
          if String.contains?(domain, "notingen.com") do
            add_error(cs, :custom_domain, "notingen.com alt alanı slug ile gelir")
          else
            cs
          end
        end)
    end
  end

  defp normalize_url_mode(nil), do: nil

  defp normalize_url_mode(mode) when is_binary(mode) do
    mode |> String.trim() |> String.downcase()
  end

  defp normalize_url_mode(mode), do: mode

  defp normalize_slug(nil), do: nil

  defp normalize_slug(slug) when is_binary(slug) do
    slug
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9-]+/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
  end

  defp normalize_domain(nil), do: nil
  defp normalize_domain(""), do: nil

  defp normalize_domain(domain) when is_binary(domain) do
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

  defp trim_or_nil(nil), do: nil

  defp trim_or_nil(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  def reserved_slugs do
    ~w(
      www app api admin panel login logout session static assets mail ftp blog
      support help status docs mcp live phoenix health u p register giris kayit
      notingen vault
    )
  end

  defp reserved_domains do
    ~w(
      notingen.com
      www.notingen.com
      panel.e-any.online
      e-any.online
      www.e-any.online
    )
  end
end
