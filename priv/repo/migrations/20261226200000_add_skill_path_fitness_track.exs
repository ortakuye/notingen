defmodule EAnyPanel.Repo.Migrations.AddSkillPathFitnessTrack do
  use Ecto.Migration

  def change do
    create table(:skill_path_settings) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :active_pack_id, :string, null: false, default: "football"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:skill_path_settings, [:user_id])

    alter table(:skill_path_node_progress) do
      add :target_reps, :integer
    end
  end
end
