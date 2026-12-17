defmodule EAnyPanel.Messaging.Space do
  use Ecto.Schema
  import Ecto.Changeset

  schema "messaging_spaces" do
    field :name, :string
    field :slug, :string
    field :invite_token, :string
    field :private, :boolean, default: true
    belongs_to :owner, EAnyPanel.Accounts.User, foreign_key: :owner_id
    has_many :members, EAnyPanel.Messaging.SpaceMember
    has_many :channels, EAnyPanel.Messaging.Conversation, foreign_key: :space_id

    timestamps(type: :utc_datetime)
  end

  def changeset(space, attrs) do
    space
    |> cast(attrs, [:name, :slug, :owner_id, :invite_token, :private])
    |> validate_required([:name, :slug, :owner_id])
    |> unique_constraint(:slug)
    |> unique_constraint(:invite_token)
  end
end
