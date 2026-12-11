defmodule EAnyPanel.Messaging.Message do
  use Ecto.Schema
  import Ecto.Changeset

  schema "messages" do
    belongs_to :conversation, EAnyPanel.Messaging.Conversation
    belongs_to :user, EAnyPanel.Accounts.User
    field :body, :string, default: ""
    field :attachment_type, :string
    field :attachment_id, :integer
    field :edited_at, :utc_datetime
    field :client_id, :string, virtual: true

    timestamps(type: :utc_datetime)
  end

  def changeset(message, attrs) do
    message
    |> cast(attrs, [
      :conversation_id,
      :user_id,
      :body,
      :attachment_type,
      :attachment_id,
      :edited_at
    ])
    |> validate_required([:conversation_id, :user_id, :body])
    |> validate_length(:body, min: 1, max: 8000)
  end
end
