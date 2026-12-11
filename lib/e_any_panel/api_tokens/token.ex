defmodule EAnyPanel.ApiTokens.Token do
  use Ecto.Schema
  import Ecto.Changeset

  schema "api_tokens" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :name, :string
    field :token_hash, :string
    field :token_prefix, :string
    field :last_used_at, :utc_datetime
    field :revoked_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(token, attrs) do
    token
    |> cast(attrs, [:name])
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> update_change(:name, &String.trim/1)
  end
end
