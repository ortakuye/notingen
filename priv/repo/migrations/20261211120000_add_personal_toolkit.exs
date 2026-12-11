defmodule EAnyPanel.Repo.Migrations.AddPersonalToolkit do
  use Ecto.Migration

  def change do
    alter table(:bookmarks) do
      add_if_not_exists :tags, :string, default: ""
      add_if_not_exists :folder, :string, default: ""
    end

    create_if_not_exists index(:bookmarks, [:folder])

    create table(:file_documents) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :title, :string, null: false
      add :folder, :string, default: "", null: false
      add :slug, :string, null: false
      add :body, :binary
      add :relative_path, :string, null: false
      add :content_sha256, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:file_documents, [:user_id, :relative_path])
    create index(:file_documents, [:user_id, :kind])

    create table(:reminders) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :title, :string, null: false
      add :body, :binary
      add :due_at, :utc_datetime, null: false
      add :recurrence, :string, default: "none", null: false
      add :done_at, :utc_datetime
      add :notified_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:reminders, [:user_id, :due_at])

    create table(:shopping_lists) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :name, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:shopping_lists, [:user_id, :name])

    create table(:shopping_items) do
      add :shopping_list_id, references(:shopping_lists, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :quantity, :string, default: "1", null: false
      add :checked, :boolean, default: false, null: false
      add :position, :integer, default: 0, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:shopping_items, [:user_id, :shopping_list_id])

    create table(:tracked_products) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :url, :text, null: false
      add :title, :string, null: false
      add :target_price, :decimal
      add :currency, :string, default: "TRY", null: false
      add :last_price, :decimal
      add :previous_price, :decimal
      add :last_checked_at, :utc_datetime
      add :price_drop, :boolean, default: false, null: false
      add :drop_reason, :string
      add :extractor, :string, default: "auto", null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:tracked_products, [:user_id, :url])
    create index(:tracked_products, [:user_id, :price_drop])

    create table(:price_snapshots) do
      add :tracked_product_id, references(:tracked_products, on_delete: :delete_all), null: false
      add :amount, :decimal, null: false
      add :currency, :string
      add :source, :string
      add :fetched_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:price_snapshots, [:tracked_product_id, :fetched_at])

    create table(:api_tokens) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :token_hash, :string, null: false
      add :token_prefix, :string, null: false
      add :last_used_at, :utc_datetime
      add :revoked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:api_tokens, [:token_hash])
    create index(:api_tokens, [:user_id])
  end
end
