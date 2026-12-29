defmodule EAnyPanel.Repo.Migrations.CreateSkillPath do
  use Ecto.Migration

  def change do
    create table(:skill_path_profiles) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :pack_id, :string, null: false
      add :fields, :map, null: false, default: %{}
      add :skill_ratings, :map, null: false, default: %{}
      add :idol_id, :string
      add :reviewer_user_id, references(:users, on_delete: :nilify_all)
      add :xp, :integer, null: false, default: 0
      add :streak, :integer, null: false, default: 0
      add :last_trained_on, :date
      add :note_id, references(:hub_entries, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create unique_index(:skill_path_profiles, [:user_id, :pack_id])
    create index(:skill_path_profiles, [:pack_id, :idol_id])

    create table(:skill_path_metric_samples) do
      add :profile_id, references(:skill_path_profiles, on_delete: :delete_all), null: false
      add :recorded_at, :utc_datetime, null: false
      add :metrics, :map, null: false, default: %{}

      timestamps(type: :utc_datetime)
    end

    create index(:skill_path_metric_samples, [:profile_id, :recorded_at])

    create table(:skill_path_node_progress) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :pack_id, :string, null: false
      add :node_id, :string, null: false
      add :status, :string, null: false, default: "open"
      add :badge, :string, null: false, default: "none"
      add :practice_count, :integer, null: false, default: 0
      add :best_score, :integer, null: false, default: 0
      add :completed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:skill_path_node_progress, [:user_id, :pack_id, :node_id])

    create table(:skill_path_logs) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :pack_id, :string, null: false
      add :focus, :string, null: false, default: ""
      add :duration_min, :integer, null: false, default: 0
      add :energy, :integer, null: false, default: 3
      add :note, :string, null: false, default: ""
      add :environment, :string, null: false, default: ""
      add :source, :string, null: false, default: "quick"
      add :move_id, :string
      add :xp_awarded, :integer, null: false, default: 0
      add :note_id, references(:hub_entries, on_delete: :nilify_all)
      add :message_id, :integer

      timestamps(type: :utc_datetime)
    end

    create index(:skill_path_logs, [:user_id, :pack_id, :inserted_at])
    create index(:skill_path_logs, [:pack_id, :inserted_at])

    create table(:skill_path_attempts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :pack_id, :string, null: false
      add :move_id, :string, null: false
      add :video_relpath, :string
      add :video_url, :string
      add :status, :string, null: false, default: "pending"
      add :feedback, :string, null: false, default: ""
      add :reviewer_user_id, references(:users, on_delete: :nilify_all)
      add :note_id, references(:hub_entries, on_delete: :nilify_all)
      add :message_id, :integer
      add :conversation_id, :integer

      timestamps(type: :utc_datetime)
    end

    create index(:skill_path_attempts, [:user_id, :status])
    create index(:skill_path_attempts, [:reviewer_user_id, :status])

    create table(:skill_path_move_media) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :pack_id, :string, null: false
      add :move_id, :string, null: false
      add :youtube_url, :string, null: false, default: ""

      timestamps(type: :utc_datetime)
    end

    create unique_index(:skill_path_move_media, [:user_id, :pack_id, :move_id])
  end
end
