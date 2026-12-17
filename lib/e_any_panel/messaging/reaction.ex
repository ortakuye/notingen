defmodule EAnyPanel.Messaging.Reaction do
  use Ecto.Schema
  import Ecto.Changeset

  schema "message_reactions" do
    belongs_to :message, EAnyPanel.Messaging.Message
    belongs_to :user, EAnyPanel.Accounts.User
    field :emoji, :string

    timestamps(type: :utc_datetime)
  end

  def changeset(reaction, attrs) do
    reaction
    |> cast(attrs, [:message_id, :user_id, :emoji])
    |> validate_required([:message_id, :user_id, :emoji])
    |> validate_length(:emoji, min: 1, max: 16)
    |> unique_constraint([:message_id, :user_id, :emoji])
  end
end
