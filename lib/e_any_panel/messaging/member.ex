defmodule EAnyPanel.Messaging.Member do
  use Ecto.Schema
  import Ecto.Changeset

  schema "conversation_members" do
    belongs_to :conversation, EAnyPanel.Messaging.Conversation
    belongs_to :user, EAnyPanel.Accounts.User
    field :last_read_at, :utc_datetime
    field :joined_at, :utc_datetime
    field :pinned, :boolean, default: false
    field :muted, :boolean, default: false
    field :role, :string, default: "member"
    field :last_seen_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(member, attrs) do
    member
    |> cast(attrs, [
      :conversation_id,
      :user_id,
      :last_read_at,
      :joined_at,
      :pinned,
      :muted,
      :role,
      :last_seen_at
    ])
    |> validate_required([:conversation_id, :user_id, :joined_at])
    |> validate_inclusion(:role, ~w(owner admin member))
    |> unique_constraint([:conversation_id, :user_id])
  end
end
