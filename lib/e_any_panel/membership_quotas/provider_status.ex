defmodule EAnyPanel.MembershipQuotas.ProviderStatus do
  use Ecto.Schema
  import Ecto.Changeset

  @providers ~w(cursor chatgpt antigravity)
  @auto_statuses ~w(unchecked unsupported unavailable ok error)

  schema "membership_quota_providers" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :provider, :string
    field :auto_status, :string, default: "unchecked"
    field :auto_detail, :string, default: ""
    field :last_checked_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def providers, do: @providers
  def auto_statuses, do: @auto_statuses

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:provider, :auto_status, :auto_detail, :last_checked_at])
    |> validate_required([:provider, :auto_status])
    |> validate_inclusion(:provider, @providers)
    |> validate_inclusion(:auto_status, @auto_statuses)
    |> unique_constraint([:user_id, :provider])
  end
end
