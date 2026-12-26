defmodule EAnyPanel.SkillPath.NutritionCheck do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_nutrition_checks" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :activity_slug, :string
    field :checked_on, :date
    field :checks, :map, default: %{}
    field :note_id, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(check, attrs) do
    check
    |> cast(attrs, [:activity_slug, :checked_on, :checks, :note_id])
    |> validate_required([:activity_slug, :checked_on])
    |> unique_constraint([:user_id, :activity_slug, :checked_on])
  end
end
