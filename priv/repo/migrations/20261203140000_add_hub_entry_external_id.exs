defmodule EAnyPanel.Repo.Migrations.AddHubEntryExternalId do
  use Ecto.Migration

  def change do
    alter table(:hub_entries) do
      add :external_id, :string
    end

    create unique_index(:hub_entries, [:user_id, :external_id],
             name: :hub_entries_user_id_external_id_index,
             where: "external_id IS NOT NULL"
           )
  end
end
