defmodule EAnyPanel.Repo.Migrations.CreateMdNotesStorage do
  use Ecto.Migration

  def change do
    create table(:md_notes) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :note_uid, :uuid, null: false
      add :title, :string, null: false
      add :folder_path, :string, null: false, default: ""
      add :filename, :string, null: false, default: "note.md"
      # Body is NULL when "server" is not among storage_targets.
      add :body, :binary
      add :revision, :integer, null: false, default: 1
      add :parent_revision, :integer
      add :content_hash, :string, null: false, default: ""
      add :storage_targets, {:array, :string}, null: false, default: ["server"]
      add :sync_status, :string, null: false, default: "local_only"
      add :device_states, :map, null: false, default: %{}
      add :last_synced_at, :utc_datetime
      add :deleted_at, :utc_datetime
      add :local_path_hint, :string
      add :github_owner, :string
      add :github_repo, :string
      add :github_path, :string
      add :github_sha, :string
      add :hub_entry_id, references(:hub_entries, on_delete: :nilify_all)
      add :favorite, :boolean, null: false, default: false
      add :pinned, :boolean, null: false, default: false
      add :auto_sync, :boolean, null: false, default: true
      add :dox_managed, :boolean, null: false, default: false

      # Universal date / workflow fields (ADR-005)
      add :document_date, :date
      add :due_at, :utc_datetime
      add :completed_at, :utc_datetime
      add :reminder_at, :utc_datetime
      add :timezone, :string, null: false, default: "Europe/Istanbul"
      add :all_day, :boolean, null: false, default: true
      add :recurrence, :string, null: false, default: "none"
      add :workflow_status, :string, null: false, default: "note"
      add :priority, :string, null: false, default: "normal"
      add :customer, :string
      add :project, :string
      add :sap_module, :string
      add :planned_minutes, :integer
      add :actual_minutes, :integer
      add :calendar_color, :string
      add :personal, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:md_notes, [:user_id, :note_uid])
    create index(:md_notes, [:user_id, :folder_path])
    create index(:md_notes, [:user_id, :deleted_at])
    create index(:md_notes, [:user_id, :sync_status])
    create index(:md_notes, [:user_id, :document_date])
    create index(:md_notes, [:user_id, :due_at])
    create index(:md_notes, [:user_id, :completed_at])
    create index(:md_notes, [:user_id, :workflow_status])

    create table(:md_note_revisions) do
      add :md_note_id, references(:md_notes, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :revision, :integer, null: false
      add :parent_revision, :integer
      add :content_hash, :string, null: false
      add :body, :binary
      add :device_id, :string
      add :source, :string, null: false, default: "server"

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:md_note_revisions, [:md_note_id, :revision])
    create index(:md_note_revisions, [:user_id, :md_note_id])

    create table(:md_sync_jobs) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :note_uid, :uuid, null: false
      add :operation, :string, null: false
      add :target, :string, null: false
      add :payload, :map, null: false, default: %{}
      add :status, :string, null: false, default: "pending"
      add :attempts, :integer, null: false, default: 0
      add :last_error, :string
      add :next_retry_at, :utc_datetime
      add :idempotency_key, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:md_sync_jobs, [:user_id, :idempotency_key])
    create index(:md_sync_jobs, [:user_id, :status, :next_retry_at])

    create table(:user_storage_settings) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :default_targets, {:array, :string}, null: false, default: ["server"]
      add :auto_sync, :boolean, null: false, default: true
      add :github_token, :binary
      add :github_default_owner, :string
      add :github_default_repo, :string
      add :github_default_branch, :string, default: "main"
      add :github_notes_root, :string, default: "Notlar"
      add :dox_enabled, :boolean, null: false, default: true
      add :device_id, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:user_storage_settings, [:user_id])

    create table(:calendar_accounts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :provider, :string, null: false
      add :label, :string, null: false
      add :external_account_id, :string
      add :access_token, :binary
      add :refresh_token, :binary
      add :token_expires_at, :utc_datetime
      add :sync_mode, :string, null: false, default: "view"
      add :enabled, :boolean, null: false, default: true
      add :color, :string, default: "#0d9488"
      add :share_level, :string, null: false, default: "title_dates"
      add :date_kinds, {:array, :string}, null: false, default: ["due_at"]
      add :meta, :map, null: false, default: %{}

      timestamps(type: :utc_datetime)
    end

    create index(:calendar_accounts, [:user_id, :provider])

    create table(:calendar_event_links) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :md_note_id, references(:md_notes, on_delete: :delete_all), null: false
      add :calendar_account_id, references(:calendar_accounts, on_delete: :delete_all)
      add :date_kind, :string, null: false
      add :external_event_id, :string
      add :external_calendar_id, :string
      add :last_synced_at, :utc_datetime
      add :payload_hash, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(
             :calendar_event_links,
             [:user_id, :md_note_id, :date_kind, :calendar_account_id],
             name: :calendar_event_links_unique_link
           )

    create index(:calendar_event_links, [:user_id, :external_event_id])

    create table(:calendar_saved_views) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :filters, :map, null: false, default: %{}
      add :date_kinds, {:array, :string}, null: false, default: ["due_at", "document_date"]
      add :position, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create unique_index(:calendar_saved_views, [:user_id, :name])
  end
end
