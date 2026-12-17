defmodule EAnyPanel.Repo.Migrations.ExpandNotingenVaultApprovals do
  use Ecto.Migration

  def change do
    alter table(:vault_requests) do
      add_if_not_exists :agent_name, :string, default: ""
      add_if_not_exists :agent_token_prefix, :string, default: ""
      add_if_not_exists :purpose, :string, default: ""
      add_if_not_exists :scope, :string, default: "use"
      add_if_not_exists :target, :string, default: ""
      add_if_not_exists :item_kind, :string, default: "password"
      add_if_not_exists :item_query, :string, default: ""
      add_if_not_exists :item_id, :string
      add_if_not_exists :ttl_seconds, :integer, default: 300
      add_if_not_exists :delivery_mode, :string, default: "brokered"
      add_if_not_exists :agent_public_key, :text
      add_if_not_exists :device_only, :boolean, default: false
      add_if_not_exists :flagged_external, :boolean, default: false
      add_if_not_exists :flag_reason, :string, default: ""
      add_if_not_exists :grant_until, :utc_datetime
      add_if_not_exists :approved_at, :utc_datetime
      add_if_not_exists :denied_at, :utc_datetime
      add_if_not_exists :revoked_at, :utc_datetime
      add_if_not_exists :used_at, :utc_datetime
      add_if_not_exists :expires_at, :utc_datetime
      add_if_not_exists :grant_token_hash, :string
      add_if_not_exists :sealed_blob, :binary
      add_if_not_exists :delivery_note, :string, default: ""
    end

    create_if_not_exists index(:vault_requests, [:user_id, :status, :inserted_at])
    create_if_not_exists index(:vault_requests, [:grant_token_hash])

    create_if_not_exists table(:approval_pins) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :pin_hash, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:approval_pins, [:user_id])

    create_if_not_exists table(:push_subscriptions) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :endpoint, :text, null: false
      add :p256dh, :string, default: ""
      add :auth, :string, default: ""
      add :user_agent, :string, default: ""

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:push_subscriptions, [:user_id, :endpoint])
  end
end
