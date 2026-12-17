defmodule EAnyPanel.Repo.Migrations.AddActivityTicketFields do
  use Ecto.Migration

  # Additive and reversible: drop columns on rollback. No data rewrite.
  def change do
    alter table(:hub_entries) do
      add :ticket_no, :string
      add :transport_no, :string
      add :sap_module, :string
      add :billable, :boolean, default: true, null: false
    end

    create index(:hub_entries, [:user_id, :ticket_no])
  end
end
