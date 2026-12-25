defmodule EAnyPanel.SkillPath.Attempt do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_attempts" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :pack_id, :string
    field :move_id, :string
    field :video_relpath, :string
    field :video_url, :string
    field :status, :string, default: "pending"
    field :feedback, :string, default: ""
    field :reviewer_user_id, :integer
    field :note_id, :integer
    field :message_id, :integer
    field :conversation_id, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(attempt, attrs) do
    attempt
    |> cast(attrs, [
      :pack_id,
      :move_id,
      :video_relpath,
      :video_url,
      :status,
      :feedback,
      :reviewer_user_id,
      :note_id,
      :message_id,
      :conversation_id
    ])
    |> validate_required([:pack_id, :move_id, :status])
    |> validate_inclusion(:status, ~w(pending passed retry))
  end
end
