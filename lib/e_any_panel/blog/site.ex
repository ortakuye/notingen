defmodule EAnyPanel.Blog.Site do
  use Ecto.Schema
  import Ecto.Changeset

  schema "blog_sites" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :handle, :string
    field :display_name, :string, default: ""
    field :bio, :string, default: ""
    field :links, :string, default: ""
    field :avatar_token, :string
    field :status, :string, default: "active"
    field :custom_domain, :string
    field :domain_token, :string
    field :domain_verified_at, :utc_datetime
    field :domain_checked_at, :utc_datetime
    field :domain_status, :string, default: "none"
    field :cache_rev, :integer, default: 1

    timestamps(type: :utc_datetime)
  end

  def changeset(site, attrs) do
    site
    |> cast(attrs, [
      :handle,
      :display_name,
      :bio,
      :links,
      :avatar_token,
      :status,
      :custom_domain,
      :domain_token,
      :domain_verified_at,
      :domain_checked_at,
      :domain_status,
      :cache_rev
    ])
    |> update_change(:handle, &EAnyPanel.Blog.Handle.normalize/1)
    |> update_change(:display_name, &trim/1)
    |> update_change(:bio, &trim/1)
    |> validate_required([:user_id, :handle, :status])
    |> validate_length(:display_name, max: 80)
    |> validate_length(:bio, max: 280)
    |> validate_length(:links, max: 1000)
    |> validate_inclusion(:status, ~w(active suspended))
    |> validate_inclusion(:domain_status, ~w(none pending verified failed))
    |> unique_constraint(:user_id)
    |> unique_constraint(:handle)
    |> unique_constraint(:custom_domain)
  end

  defp trim(nil), do: ""
  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(value), do: value
end
