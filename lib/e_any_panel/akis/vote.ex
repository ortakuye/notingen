defmodule EAnyPanel.Akis.Vote do
  use Ecto.Schema
  import Ecto.Changeset

  schema "akis_votes" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :target_kind, :string
    field :target_id, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(vote, attrs) do
    vote
    |> cast(attrs, [:target_kind, :target_id])
    |> validate_required([:target_kind, :target_id])
    |> validate_inclusion(:target_kind, ~w(item post))
    |> unique_constraint([:user_id, :target_kind, :target_id])
  end
end
