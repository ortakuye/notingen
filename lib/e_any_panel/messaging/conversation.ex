defmodule EAnyPanel.Messaging.Conversation do
  use Ecto.Schema
  import Ecto.Changeset

  schema "conversations" do
    field :kind, :string, default: "direct"
    field :title, :string
    belongs_to :created_by, EAnyPanel.Accounts.User, foreign_key: :created_by_id
    has_many :members, EAnyPanel.Messaging.Member
    has_many :messages, EAnyPanel.Messaging.Message

    timestamps(type: :utc_datetime)
  end

  def changeset(conversation, attrs) do
    conversation
    |> cast(attrs, [:kind, :title, :created_by_id])
    |> validate_required([:kind])
    |> validate_inclusion(:kind, ~w(direct group))
  end
end
