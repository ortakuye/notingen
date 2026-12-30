defmodule EAnyPanel.Blog.NoteMedia do
  use Ecto.Schema
  import Ecto.Changeset

  schema "note_media" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :hub_entry, EAnyPanel.HubEntry
    field :token, :string
    field :kind, :string
    field :content_type, :string
    field :byte_size, :integer
    field :relpath, :string
    field :original_filename, :string, default: ""
    field :alt, :string, default: ""
    field :caption, :string, default: ""
    field :position, :integer, default: 0

    timestamps(type: :utc_datetime)
  end

  def changeset(media, attrs) do
    media
    |> cast(attrs, [
      :user_id,
      :hub_entry_id,
      :token,
      :kind,
      :content_type,
      :byte_size,
      :relpath,
      :original_filename,
      :alt,
      :caption,
      :position
    ])
    |> validate_required([
      :user_id,
      :hub_entry_id,
      :token,
      :kind,
      :content_type,
      :byte_size,
      :relpath
    ])
    |> validate_inclusion(:kind, ~w(photo video audio file))
    |> unique_constraint(:token)
  end
end
