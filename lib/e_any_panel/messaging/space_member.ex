defmodule EAnyPanel.Messaging.SpaceMember do
  use Ecto.Schema
  import Ecto.Changeset

  schema "messaging_space_members" do
    belongs_to :space, EAnyPanel.Messaging.Space
    belongs_to :user, EAnyPanel.Accounts.User
    field :role, :string, default: "member"

    timestamps(type: :utc_datetime)
  end

  def changeset(member, attrs) do
    member
    |> cast(attrs, [:space_id, :user_id, :role])
    |> validate_required([:space_id, :user_id])
    |> validate_inclusion(:role, ~w(owner admin member))
    |> unique_constraint([:space_id, :user_id])
  end
end
