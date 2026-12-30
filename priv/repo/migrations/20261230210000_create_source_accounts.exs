defmodule EAnyPanel.Repo.Migrations.CreateSourceAccounts do
  use Ecto.Migration

  def change do
    create table(:source_accounts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :label, :string, null: false, default: ""
      add :feed_url, :string
      add :external_id, :string
      add :access_token, :binary
      add :token_expires_at, :utc_datetime
      add :status, :string, null: false, default: "active"
      add :last_sync_at, :utc_datetime
      add :last_error, :string
      add :failure_count, :integer, null: false, default: 0
      add :backoff_until, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:source_accounts, [:user_id, :status])

    create unique_index(:source_accounts, [:user_id, :kind, :external_id],
             where: "external_id IS NOT NULL",
             name: :source_accounts_user_kind_external_index
           )

    create table(:source_items) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :source_account_id, references(:source_accounts, on_delete: :nilify_all)
      add :hub_entry_id, references(:hub_entries, on_delete: :nilify_all)
      add :external_id, :string, null: false
      add :source_url, :string, null: false, default: ""
      add :source_kind, :string, null: false
      add :source_deleted, :boolean, null: false, default: false
      add :user_hidden, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:source_items, [:user_id, :source_kind, :external_id],
             name: :source_items_user_kind_external_index
           )

    create index(:source_items, [:user_id, :hub_entry_id])
    create index(:source_items, [:source_account_id])
  end
end
