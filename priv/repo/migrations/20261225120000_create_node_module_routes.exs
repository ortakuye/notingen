defmodule EAnyPanel.Repo.Migrations.CreateNodeModuleRoutes do
  use Ecto.Migration

  def change do
    create table(:node_module_routes) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :module_id, :string, null: false
      add :placement, :string, null: false, default: "local"
      add :remote_base_url, :string
      add :last_probe_ok, :boolean
      add :last_probe_at, :utc_datetime
      add :last_probe_node_name, :string
      add :last_probe_detail, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:node_module_routes, [:user_id, :module_id])
  end
end
