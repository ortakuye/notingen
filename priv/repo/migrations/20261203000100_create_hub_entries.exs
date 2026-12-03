defmodule EAnyPanel.Repo.Migrations.CreateHubEntries do
  use Ecto.Migration

  def change do
    create table(:hub_entries) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :title, :string, null: false
      add :body, :binary
      add :category, :string
      add :url, :text
      add :work_date, :date
      add :minutes, :integer, default: 0, null: false
      add :status, :string, default: "open", null: false
      timestamps(type: :utc_datetime)
    end

    create index(:hub_entries, [:user_id, :kind, :work_date])
  end
end
