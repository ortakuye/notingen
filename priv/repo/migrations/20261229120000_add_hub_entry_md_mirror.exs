defmodule EAnyPanel.Repo.Migrations.AddHubEntryMdMirror do
  use Ecto.Migration

  def change do
    alter table(:hub_entries) do
      add :md_mirror, :boolean, default: false, null: false
      add :md_folder, :string, default: "notlar", null: false
    end
  end
end
