defmodule EAnyPanel.Matchmaking.Intent do
  use Ecto.Schema
  import Ecto.Changeset

  schema "match_intents" do
    belongs_to :from_user, EAnyPanel.Accounts.User, foreign_key: :from_user_id
    belongs_to :to_user, EAnyPanel.Accounts.User, foreign_key: :to_user_id
    field :status, :string, default: "pending"
    field :reason, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def changeset(intent, attrs) do
    intent
    |> cast(attrs, [:from_user_id, :to_user_id, :status, :reason])
    |> validate_required([:from_user_id, :to_user_id, :status])
    |> validate_inclusion(:status, ~w(pending accepted declined))
    |> unique_constraint([:from_user_id, :to_user_id])
  end
end
