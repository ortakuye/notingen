defmodule EAnyPanel.SkillPath.MoveMedia do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_move_media" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :pack_id, :string
    field :move_id, :string
    field :youtube_url, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:pack_id, :move_id, :youtube_url])
    |> validate_required([:pack_id, :move_id])
    |> validate_length(:youtube_url, max: 300)
    |> unique_constraint([:user_id, :pack_id, :move_id])
  end
end
