defmodule EAnyPanel.Messaging.PresenceState do
  use Ecto.Schema
  import Ecto.Changeset

  schema "user_presence_state" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :last_seen_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(state, attrs) do
    state
    |> cast(attrs, [:user_id, :last_seen_at])
    |> validate_required([:user_id])
    |> unique_constraint(:user_id)
  end
end
