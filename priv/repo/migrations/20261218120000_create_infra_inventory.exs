defmodule EAnyPanel.Repo.Migrations.CreateInfraInventory do
  use Ecto.Migration

  def change do
    create table(:infra_hosts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :provider, :string, null: false, default: "other"
      add :hostname, :string
      add :ssh_host, :string
      add :ssh_port, :integer, default: 22
      add :ssh_user, :string
      add :personal_password_id, references(:personal_passwords, on_delete: :nilify_all)
      add :metrics_url, :string
      add :status_url, :string
      add :portainer_url, :string
      add :logs_url, :string
      add :notes, :binary
      add :sort_order, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create index(:infra_hosts, [:user_id])
    create unique_index(:infra_hosts, [:user_id, :name])

    create table(:infra_services) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :host_id, references(:infra_hosts, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :kind, :string, null: false, default: "app"
      add :role, :string
      add :group_name, :string
      add :url, :string
      add :stack_path, :string
      add :container_name, :string
      add :image, :string
      add :ports, :string
      add :connect_hint, :string
      add :personal_password_id, references(:personal_passwords, on_delete: :nilify_all)
      add :notes, :binary
      add :sort_order, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create index(:infra_services, [:user_id])
    create index(:infra_services, [:host_id])
    create unique_index(:infra_services, [:host_id, :name])
  end
end
