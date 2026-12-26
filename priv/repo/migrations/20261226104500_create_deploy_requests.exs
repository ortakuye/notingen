defmodule EAnyPanel.Repo.Migrations.CreateDeployRequests do
  use Ecto.Migration

  def change do
    create table(:deploy_requests) do
      add :target_app, :string, null: false, default: "notingen"
      add :branch, :string, null: false
      add :commit_sha, :string, null: false
      add :title, :string, null: false
      add :summary, :text, null: false, default: ""
      add :risk_level, :string, null: false, default: "medium"
      add :has_migrations, :boolean, null: false, default: false
      add :requested_by, :string, null: false
      add :status, :string, null: false, default: "pending"
      add :approved_by_user_id, references(:users, on_delete: :nilify_all)
      add :approved_at, :utc_datetime
      add :expires_at, :utc_datetime
      add :ticket_jti, :string
      add :ticket_consumed_at, :utc_datetime
      add :result_log, :text
      add :backup_path, :string
      add :rollback_image, :string

      timestamps(type: :utc_datetime)
    end

    create index(:deploy_requests, [:status, :inserted_at])
    create index(:deploy_requests, [:commit_sha])
    create unique_index(:deploy_requests, [:ticket_jti])
  end
end
