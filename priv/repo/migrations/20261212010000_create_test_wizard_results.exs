defmodule EAnyPanel.Repo.Migrations.CreateTestWizardResults do
  use Ecto.Migration

  def change do
    create table(:test_wizard_step_results) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :wizard_version, :string, null: false
      add :step_id, :string, null: false
      add :outcome, :string, null: false, default: "pending"
      add :note, :string, default: ""

      timestamps(type: :utc_datetime)
    end

    create unique_index(:test_wizard_step_results, [:user_id, :wizard_version, :step_id])
    create index(:test_wizard_step_results, [:user_id, :wizard_version, :outcome])
  end
end
