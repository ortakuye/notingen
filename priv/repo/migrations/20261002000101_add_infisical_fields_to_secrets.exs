defmodule EAnyPanel.Repo.Migrations.AddInfisicalFieldsToSecrets do
  use Ecto.Migration

  def change do
    alter table(:secrets) do
      add :infisical_path, :string, default: "/"
      add :infisical_env, :string, default: "dev"
      add :infisical_id, :string
      add :use_external, :boolean, default: false, null: false
    end
  end
end
