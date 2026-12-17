defmodule EAnyPanel.Repo.Migrations.CreatePersonalPasswords do
  use Ecto.Migration

  def change do
    create table(:personal_passwords) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :title, :string, null: false
      add :username, :binary
      add :password, :binary, null: false
      add :url, :string

      timestamps(type: :utc_datetime)
    end

    create index(:personal_passwords, [:user_id])
  end
end
