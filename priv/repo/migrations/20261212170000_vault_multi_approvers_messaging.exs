defmodule EAnyPanel.Repo.Migrations.VaultMultiApproversMessaging do
  use Ecto.Migration

  def change do
    alter table(:vault_requests) do
      add_if_not_exists :source_system, :string, default: "manual"
      add_if_not_exists :source_ref, :string, default: ""
      add_if_not_exists :required_approvals, :integer, default: 1
      add_if_not_exists :conversation_id, references(:conversations, on_delete: :nilify_all)
    end

    create_if_not_exists index(:vault_requests, [:conversation_id])
    create_if_not_exists index(:vault_requests, [:source_system])

    create_if_not_exists table(:vault_request_approvers) do
      add :vault_request_id, references(:vault_requests, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :role, :string, null: false, default: "approver"
      add :status, :string, null: false, default: "pending"
      add :note, :string, default: ""
      add :decided_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:vault_request_approvers, [:vault_request_id, :user_id])
    create_if_not_exists index(:vault_request_approvers, [:user_id, :status])

    create_if_not_exists table(:user_connectors) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :status, :string, null: false, default: "off"
      add :label, :string, default: ""

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:user_connectors, [:user_id, :kind])
  end
end
