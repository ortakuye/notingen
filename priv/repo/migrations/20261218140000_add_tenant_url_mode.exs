defmodule EAnyPanel.Repo.Migrations.AddTenantUrlMode do
  use Ecto.Migration

  def change do
    alter table(:tenants) do
      add :url_mode, :string, null: false, default: "subdomain"
    end

    create index(:tenants, [:url_mode])
  end
end
