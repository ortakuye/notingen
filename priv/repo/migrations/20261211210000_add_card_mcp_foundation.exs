defmodule EAnyPanel.Repo.Migrations.AddCardMcpFoundation do
  use Ecto.Migration

  def change do
    alter table(:api_tokens) do
      add_if_not_exists :scopes, {:array, :string}, default: []
    end

    create_if_not_exists table(:memory_items) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :body, :text, null: false
      add :sensitivity, :string, null: false, default: "personal"
      add :source, :string, default: "mcp"
      add :tags, :string, default: ""
      add :project, :string, default: ""

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:memory_items, [:user_id, :inserted_at])

    create_if_not_exists table(:audit_events) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :action, :string, null: false
      add :resource_type, :string, default: ""
      add :resource_id, :string
      add :actor_kind, :string, default: "user"
      add :tool, :string, default: ""
      add :ip, :string, default: ""
      add :details, :map, default: %{}

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create_if_not_exists index(:audit_events, [:user_id, :inserted_at])

    create_if_not_exists table(:vault_requests) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :action, :string, null: false
      add :title, :string, null: false
      add :status, :string, null: false, default: "pending"
      add :reason, :string, default: ""
      add :requested_by, :string, default: "mcp"

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:vault_requests, [:user_id, :status, :inserted_at])
  end
end
