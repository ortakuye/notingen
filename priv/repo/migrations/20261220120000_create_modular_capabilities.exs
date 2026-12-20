defmodule EAnyPanel.Repo.Migrations.CreateModularCapabilities do
  use Ecto.Migration

  def change do
    create table(:user_capabilities) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :status, :string, null: false, default: "off"
      add :config, :map, null: false, default: %{}

      timestamps(type: :utc_datetime)
    end

    create unique_index(:user_capabilities, [:user_id, :kind])

    create table(:node_identities) do
      add :did, :string, null: false
      add :public_key, :string, null: false
      add :private_key, :binary, null: false
      add :hmac_secret, :binary, null: false
      add :anchor_adapter, :string, null: false, default: "none"
      add :anchor_config, :map, null: false, default: %{}
      add :anchor_secret, :binary

      timestamps(type: :utc_datetime)
    end

    create unique_index(:node_identities, [:did])

    create table(:merkle_batches) do
      add :root_hash, :string, null: false
      add :adapter, :string, null: false, default: "none"
      add :status, :string, null: false, default: "pending"
      add :leaf_count, :integer, null: false, default: 0
      add :receipt, :map, null: false, default: %{}
      add :anchored_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:merkle_batches, [:status])

    create table(:crypto_proofs) do
      add :subject_type, :string, null: false
      add :subject_id, :string, null: false
      add :decision, :string, null: false, default: ""
      add :payload_hash, :string, null: false
      add :signature, :string, null: false
      add :public_key, :string, null: false
      add :algorithm, :string, null: false, default: "ed25519"
      add :merkle_batch_id, references(:merkle_batches, on_delete: :nilify_all)
      add :signed_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:crypto_proofs, [:payload_hash])
    create index(:crypto_proofs, [:subject_type, :subject_id])
    create index(:crypto_proofs, [:merkle_batch_id])

    create table(:guest_shares) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :page_id, references(:hub_entries, on_delete: :delete_all), null: false
      add :token_hash, :string, null: false
      add :token_prefix, :string, null: false, default: ""
      add :expires_at, :utc_datetime, null: false
      add :allowed_block_ids, {:array, :integer}, null: false, default: []
      add :include_body, :boolean, null: false, default: false
      add :signature_tier, :string, null: false, default: "pin"
      add :pin_hash, :string
      add :status, :string, null: false, default: "open"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:guest_shares, [:token_hash])
    create index(:guest_shares, [:user_id, :page_id])

    create table(:guest_signatures) do
      add :guest_share_id, references(:guest_shares, on_delete: :delete_all), null: false
      add :signer_name, :string, null: false
      add :method, :string, null: false
      add :legal_claim, :string, null: false
      add :payload_hash, :string, null: false
      add :artifact_hash, :string
      add :artifact_svg, :text
      add :cert_metadata, :map, null: false, default: %{}
      add :proof_id, references(:crypto_proofs, on_delete: :nilify_all)
      add :signed_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:guest_signatures, [:guest_share_id])

    create table(:erp_approval_envelopes) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :vault_request_id, references(:vault_requests, on_delete: :nilify_all)
      add :source, :string, null: false
      add :external_ref, :string, null: false, default: ""
      add :idempotency_key, :string, null: false
      add :title, :string, null: false
      add :summary, :string, null: false, default: ""
      add :amount, :string
      add :currency, :string
      add :callback_url, :string
      add :metadata, :map, null: false, default: %{}
      add :status, :string, null: false, default: "pending"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:erp_approval_envelopes, [:user_id, :idempotency_key])
    create index(:erp_approval_envelopes, [:vault_request_id])

    create table(:webhook_deliveries) do
      add :envelope_id, references(:erp_approval_envelopes, on_delete: :delete_all), null: false
      add :event, :string, null: false
      add :status, :string, null: false, default: "pending"
      add :attempts, :integer, null: false, default: 0
      add :next_attempt_at, :utc_datetime
      add :last_error, :string, null: false, default: ""
      add :response_status, :integer

      timestamps(type: :utc_datetime)
    end

    create index(:webhook_deliveries, [:status, :next_attempt_at])

    create table(:live_triggers) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :page_id, references(:hub_entries, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :config, :map, null: false, default: %{}
      add :enabled, :boolean, null: false, default: true
      add :last_fired_at, :utc_datetime
      add :next_fire_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:live_triggers, [:user_id, :enabled])
    create index(:live_triggers, [:page_id])

    create table(:emergency_vault_rules) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :page_id, references(:hub_entries, on_delete: :nilify_all)
      add :label, :string, null: false, default: "Acil kasa"
      add :required_approvals, :integer, null: false, default: 2
      add :inactivity_days, :integer
      add :cancel_window_hours, :integer, null: false, default: 24
      add :last_checkin_at, :utc_datetime, null: false
      add :status, :string, null: false, default: "armed"
      add :vault_request_id, references(:vault_requests, on_delete: :nilify_all)
      add :unlock_requested_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:emergency_vault_rules, [:user_id, :status])

    create table(:emergency_vault_trustees) do
      add :rule_id, references(:emergency_vault_rules, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:emergency_vault_trustees, [:rule_id, :user_id])
  end
end
