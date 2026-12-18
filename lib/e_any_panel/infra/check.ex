defmodule EAnyPanel.Infra.Check do
  use Ecto.Schema
  import Ecto.Changeset

  schema "infra_checks" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :domain, EAnyPanel.Infra.Domain

    field :kind, :string
    field :source, :string
    field :summary, :string
    field :payload, :map, default: %{}
    field :checked_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(check, attrs) do
    check
    |> cast(attrs, [:kind, :source, :summary, :payload, :checked_at])
    |> validate_required([:kind, :source, :checked_at])
  end
end
