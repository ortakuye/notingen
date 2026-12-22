defmodule EAnyPanel.Repo.Migrations.AddGuestDisplayNameAndDemoteGuestAdmins do
  use Ecto.Migration

  def up do
    alter table(:users) do
      add :display_name, :string
    end

    execute("UPDATE users SET role = 'viewer' WHERE guest = true AND role = 'admin'")
  end

  def down do
    alter table(:users) do
      remove :display_name
    end
  end
end
