defmodule EAnyPanel.Repo.Migrations.CreateAkis do
  use Ecto.Migration

  def change do
    create table(:akis_feeds) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :url, :string, null: false
      add :title, :string, null: false, default: ""
      add :last_fetched_at, :utc_datetime
      add :last_error, :string, null: false, default: ""
      add :status, :string, null: false, default: "ok"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:akis_feeds, [:user_id, :url])
    create index(:akis_feeds, [:user_id])

    create table(:akis_items) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :feed_id, references(:akis_feeds, on_delete: :delete_all)
      add :hub_entry_id, references(:hub_entries, on_delete: :nilify_all)
      add :source, :string, null: false, default: "pin"
      add :guid, :string, null: false, default: ""
      add :url, :string
      add :title, :string, null: false, default: ""
      add :body, :text, null: false, default: ""
      add :image_url, :string
      add :domain, :string
      add :favicon_url, :string
      add :tags, :string, null: false, default: ""
      add :category, :string, null: false, default: "Not"
      add :personal_note, :text, null: false, default: ""
      add :vote_count, :integer, null: false, default: 0
      add :published_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:akis_items, [:user_id, :published_at])

    create unique_index(:akis_items, [:user_id, :feed_id, :guid],
             where: "feed_id IS NOT NULL AND guid <> ''",
             name: :akis_items_feed_guid_index
           )

    create table(:akis_posts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :item_id, references(:akis_items, on_delete: :nilify_all)
      add :hub_entry_id, references(:hub_entries, on_delete: :nilify_all)
      add :title, :string, null: false, default: ""
      add :body, :text, null: false, default: ""
      add :url, :string
      add :image_url, :string
      add :domain, :string
      add :favicon_url, :string
      add :tags, :string, null: false, default: ""
      add :category, :string, null: false, default: "Not"
      add :vote_count, :integer, null: false, default: 0
      add :published_at, :utc_datetime, null: false
      add :revoked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:akis_posts, [:published_at])
    create index(:akis_posts, [:vote_count])
    create index(:akis_posts, [:user_id])

    create unique_index(:akis_posts, [:item_id],
             where: "item_id IS NOT NULL AND revoked_at IS NULL",
             name: :akis_posts_item_id_live_index
           )

    create table(:akis_votes) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :target_kind, :string, null: false
      add :target_id, :integer, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:akis_votes, [:user_id, :target_kind, :target_id])
    create index(:akis_votes, [:target_kind, :target_id])

    create table(:akis_annotations) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :target_kind, :string, null: false
      add :target_id, :integer, null: false
      add :body, :text, null: false, default: ""

      timestamps(type: :utc_datetime)
    end

    create index(:akis_annotations, [:target_kind, :target_id])
    create index(:akis_annotations, [:user_id])
  end
end
