defmodule EAnyPanel.Repo.Migrations.AddGuestAndUsernameToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :guest, :boolean, null: false, default: false
      add :username, :string
    end

    create unique_index(:users, [:username], where: "username IS NOT NULL")
    create index(:users, [:guest])
  end
end
