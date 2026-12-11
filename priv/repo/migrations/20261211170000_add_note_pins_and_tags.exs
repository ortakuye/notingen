defmodule EAnyPanel.Repo.Migrations.AddNotePinsAndTags do
  use Ecto.Migration

  def change do
    alter table(:hub_entries) do
      add :pinned, :boolean, default: false, null: false
      add :tags, :string, default: ""
    end

    create index(:hub_entries, [:user_id, :pinned])
  end
end
