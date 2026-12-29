defmodule EAnyPanel.SkillPath.Profile do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_profiles" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :pack_id, :string
    field :fields, :map, default: %{}
    field :skill_ratings, :map, default: %{}
    field :idol_id, :string
    field :reviewer_user_id, :integer
    field :xp, :integer, default: 0
    field :streak, :integer, default: 0
    field :last_trained_on, :date
    field :note_id, :integer
    field :active_idol_path, :string, default: "genel"
    field :weak_foot_on, :date

    timestamps(type: :utc_datetime)
  end

  def changeset(profile, attrs) do
    profile
    |> cast(attrs, [
      :pack_id,
      :fields,
      :skill_ratings,
      :idol_id,
      :reviewer_user_id,
      :xp,
      :streak,
      :last_trained_on,
      :note_id,
      :active_idol_path,
      :weak_foot_on
    ])
    |> validate_required([:pack_id])
    |> unique_constraint([:user_id, :pack_id])
  end
end
