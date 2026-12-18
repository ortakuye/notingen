defmodule EAnyPanel.Accounts.UserIdentity do
  use Ecto.Schema
  import Ecto.Changeset

  schema "user_identities" do
    field :provider, :string
    field :uid, :string

    belongs_to :user, EAnyPanel.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(identity, attrs) do
    identity
    |> cast(attrs, [:provider, :uid, :user_id])
    |> validate_required([:provider, :uid, :user_id])
    |> validate_inclusion(:provider, ~w(google github microsoft))
    |> unique_constraint([:provider, :uid])
    |> foreign_key_constraint(:user_id)
  end
end
