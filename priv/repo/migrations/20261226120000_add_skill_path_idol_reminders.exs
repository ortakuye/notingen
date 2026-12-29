defmodule EAnyPanel.Repo.Migrations.AddSkillPathIdolReminders do
  use Ecto.Migration

  def change do
    alter table(:skill_path_profiles) do
      add :active_idol_path, :string, null: false, default: "genel"
      add :weak_foot_on, :date
    end

    alter table(:skill_path_node_progress) do
      add :needs_practice, :boolean, null: false, default: false
      add :struggle_count, :integer, null: false, default: 0
      add :mastery_stars, :integer, null: false, default: 0
      add :next_reminder_at, :utc_datetime
      add :reminder_interval_days, :integer, null: false, default: 1
    end

    create index(:skill_path_node_progress, [:user_id, :pack_id, :needs_practice])
    create index(:skill_path_node_progress, [:user_id, :next_reminder_at])
  end
end
