defmodule EAnyPanel.Repo.Migrations.CreateSkillPathNutritionChecks do
  use Ecto.Migration

  def change do
    create table(:skill_path_nutrition_checks) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :activity_slug, :string, null: false
      add :checked_on, :date, null: false
      add :checks, :map, null: false, default: %{}
      add :note_id, :integer

      timestamps(type: :utc_datetime)
    end

    create unique_index(:skill_path_nutrition_checks, [:user_id, :activity_slug, :checked_on])
    create index(:skill_path_nutrition_checks, [:user_id, :checked_on])
  end
end
