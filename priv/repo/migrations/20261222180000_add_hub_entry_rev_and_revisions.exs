defmodule EAnyPanel.Repo.Migrations.AddHubEntryRevAndRevisions do
  use Ecto.Migration

  def change do
    alter table(:hub_entries) do
      add :rev, :integer, null: false, default: 1
    end

    create table(:hub_entry_revisions) do
      add :hub_entry_id, references(:hub_entries, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :rev, :integer, null: false
      add :title, :string, null: false
      add :body, :binary
      add :source, :string, null: false, default: "autosave"

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:hub_entry_revisions, [:hub_entry_id, :rev])
    create index(:hub_entry_revisions, [:user_id, :hub_entry_id])
  end
end
