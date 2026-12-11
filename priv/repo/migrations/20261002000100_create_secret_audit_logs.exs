defmodule EAnyPanel.Repo.Migrations.CreateSecretAuditLogs do
  use Ecto.Migration

  def change do
    create table(:secret_audit_logs) do
      add :actor, :string, null: false
      add :action, :string, null: false
      add :secret_ref, :string, null: false
      add :source, :string, null: false
      add :result, :string, null: false
      add :ip, :string
      timestamps()
    end

    create index(:secret_audit_logs, [:actor])
    create index(:secret_audit_logs, [:inserted_at])
  end
end
