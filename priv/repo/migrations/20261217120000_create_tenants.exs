defmodule EAnyPanel.Repo.Migrations.CreateTenants do
  use Ecto.Migration

  def change do
    create table(:tenants) do
      add :name, :string, null: false
      add :slug, :string, null: false
      add :custom_domain, :string
      add :primary, :boolean, null: false, default: true
      add :owner_user_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:tenants, [:slug])
    create unique_index(:tenants, [:custom_domain], where: "custom_domain IS NOT NULL")
    create index(:tenants, [:owner_user_id])

    create unique_index(:tenants, [:owner_user_id],
             where: "\"primary\" = true",
             name: :tenants_owner_primary_index
           )
  end
end
