defmodule EAnyPanel.Tenants.Tenant do
  use Ecto.Schema
  import Ecto.Changeset

  alias EAnyPanel.Accounts.User

  schema "tenants" do
    field :name, :string
    field :slug, :string
    field :custom_domain, :string
    field :primary, :boolean, default: true

    belongs_to :owner, User, foreign_key: :owner_user_id

    timestamps(type: :utc_datetime)
  end

  @slug_format ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/
  @domain_format ~r/^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,}$/

  def changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [:name, :slug, :custom_domain, :primary, :owner_user_id])
    |> update_change(:name, &trim_or_nil/1)
    |> update_change(:slug, &normalize_slug/1)
    |> update_change(:custom_domain, &normalize_domain/1)
    |> validate_required([:name, :slug, :owner_user_id])
    |> validate_length(:name, min: 2, max: 80)
    |> validate_length(:slug, min: 2, max: 48)
    |> validate_format(:slug, @slug_format,
      message: "küçük harf, rakam ve tire kullanın (ör. koksan)"
    )
    |> validate_exclusion(:slug, reserved_slugs(), message: "bu slug ayrılmış")
    |> maybe_validate_domain()
    |> unique_constraint(:slug)
    |> unique_constraint(:custom_domain)
    |> unique_constraint(:owner_user_id, name: :tenants_owner_primary_index)
    |> foreign_key_constraint(:owner_user_id)
  end

  def domain_changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [:name, :slug, :custom_domain])
    |> update_change(:name, &trim_or_nil/1)
    |> update_change(:slug, &normalize_slug/1)
    |> update_change(:custom_domain, &normalize_domain/1)
    |> validate_required([:name, :slug])
    |> validate_length(:name, min: 2, max: 80)
    |> validate_length(:slug, min: 2, max: 48)
    |> validate_format(:slug, @slug_format,
      message: "küçük harf, rakam ve tire kullanın (ör. koksan)"
    )
    |> validate_exclusion(:slug, reserved_slugs(), message: "bu slug ayrılmış")
    |> maybe_validate_domain()
    |> unique_constraint(:slug)
    |> unique_constraint(:custom_domain)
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

  defp reserved_slugs do
    ~w(www app api admin panel login static assets mail ftp blog support help status docs)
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
