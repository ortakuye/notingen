defmodule EAnyPanel.Messaging.Message do
  use Ecto.Schema
  import Ecto.Changeset

  schema "messages" do
    belongs_to :conversation, EAnyPanel.Messaging.Conversation
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :reply_to, EAnyPanel.Messaging.Message, foreign_key: :reply_to_id
    belongs_to :forwarded_from, EAnyPanel.Messaging.Message, foreign_key: :forwarded_from_id
    field :body, :string, default: ""
    field :attachment_type, :string
    field :attachment_id, :integer
    field :edited_at, :utc_datetime
    field :deleted_at, :utc_datetime
    field :media_kind, :string
    field :media_url, :string
    field :media_thumb_url, :string
    field :media_meta, :map, default: %{}
    field :client_id, :string, virtual: true
    has_many :reactions, EAnyPanel.Messaging.Reaction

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
      :edited_at,
      :deleted_at,
      :reply_to_id,
      :forwarded_from_id,
      :media_kind,
      :media_url,
      :media_thumb_url,
      :media_meta
    ])
    |> validate_required([:conversation_id, :user_id])
    |> validate_body_or_media()
    |> validate_length(:body, max: 8000)
    |> validate_media_kind()
  end

  defp validate_media_kind(changeset) do
    case get_field(changeset, :media_kind) do
      nil -> changeset
      kind when kind in ~w(image file voice link) -> changeset
      _ -> add_error(changeset, :media_kind, "geçersiz")
    end
  end

  defp validate_body_or_media(changeset) do
    body = get_field(changeset, :body) || ""
    media = get_field(changeset, :media_kind)
    attachment = get_field(changeset, :attachment_type)
    deleted? = not is_nil(get_field(changeset, :deleted_at))

    if (deleted? or String.trim(body) != "" or media) || attachment do
      changeset
    else
      add_error(changeset, :body, "boş olamaz")
    end
  end
end
