defmodule EAnyPanel.Repo.Migrations.AddContentBlocksAndMessaging do
  use Ecto.Migration

  def change do
    create_if_not_exists table(:content_blocks) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :page_id, references(:hub_entries, on_delete: :delete_all), null: false
      add :type, :string, null: false
      add :position, :integer, null: false, default: 0
      add :attrs, :binary
      add :checked, :boolean, default: false, null: false
      add :due_at, :utc_datetime
      add :notified_at, :utc_datetime
      add :legacy_table, :string
      add :legacy_id, :bigint
      add :shareable, :boolean, default: true, null: false

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:content_blocks, [:user_id, :type])
    create_if_not_exists index(:content_blocks, [:page_id, :position])
    create_if_not_exists index(:content_blocks, [:user_id, :due_at])
    create_if_not_exists index(:content_blocks, [:user_id, :checked, :type])
    create_if_not_exists unique_index(:content_blocks, [:legacy_table, :legacy_id])

    create_if_not_exists table(:content_templates) do
      add :user_id, references(:users, on_delete: :delete_all)
      add :slug, :string, null: false
      add :title, :string, null: false
      add :description, :string, default: ""
      add :builtin, :boolean, default: false, null: false
      add :blocks, :binary

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:content_templates, [:user_id, :slug])
    create_if_not_exists index(:content_templates, [:builtin])

    create_if_not_exists table(:content_migration_runs) do
      add :user_id, references(:users, on_delete: :delete_all)
      add :source, :string, null: false
      add :status, :string, null: false, default: "done"
      add :copied, :integer, default: 0, null: false
      add :meta, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:content_migration_runs, [:user_id, :source])

    # Messaging speed helpers (tables may already exist from social foundation).
    create_if_not_exists index(:messages, [:conversation_id, :id])
    create_if_not_exists index(:conversation_members, [:user_id, :conversation_id])
  end
end
