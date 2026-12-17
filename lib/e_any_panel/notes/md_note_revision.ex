defmodule EAnyPanel.Notes.MdNoteRevision do
  use Ecto.Schema
  import Ecto.Changeset

  schema "md_note_revisions" do
    belongs_to :md_note, EAnyPanel.Notes.MdNote
    belongs_to :user, EAnyPanel.Accounts.User

    field :revision, :integer
    field :parent_revision, :integer
    field :content_hash, :string
    field :body, EAnyPanel.Vault.EncryptedString
    field :device_id, :string
    field :source, :string, default: "server"

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(rev, attrs) do
    rev
    |> cast(attrs, [
      :md_note_id,
      :user_id,
      :revision,
      :parent_revision,
      :content_hash,
      :body,
      :device_id,
      :source
    ])
    |> validate_required([:md_note_id, :user_id, :revision, :content_hash, :source])
  end
end
