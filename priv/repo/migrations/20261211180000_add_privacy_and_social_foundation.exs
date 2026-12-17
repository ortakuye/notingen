defmodule EAnyPanel.Repo.Migrations.AddPrivacyAndSocialFoundation do
  use Ecto.Migration

  def change do
    alter table(:hub_entries) do
      add_if_not_exists :visibility, :string, default: "private", null: false
      add_if_not_exists :public_slug, :string
      add_if_not_exists :shared_at, :utc_datetime
    end

    create_if_not_exists index(:hub_entries, [:visibility])
    create_if_not_exists unique_index(:hub_entries, [:public_slug])

    create_if_not_exists table(:item_shares) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :item_type, :string, null: false
      add :item_id, :bigint, null: false
      add :visibility, :string, null: false, default: "private"
      add :public_slug, :string
      add :shared_at, :utc_datetime
      add :revoked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:item_shares, [:user_id, :item_type, :item_id])
    create_if_not_exists unique_index(:item_shares, [:public_slug])

    create_if_not_exists table(:conversations) do
      add :kind, :string, null: false, default: "direct"
      add :title, :string
      add :created_by_id, references(:users, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists table(:conversation_members) do
      add :conversation_id, references(:conversations, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :last_read_at, :utc_datetime
      add :joined_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:conversation_members, [:conversation_id, :user_id])
    create_if_not_exists index(:conversation_members, [:user_id])

    create_if_not_exists table(:messages) do
      add :conversation_id, references(:conversations, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :body, :text, null: false, default: ""
      add :attachment_type, :string
      add :attachment_id, :bigint
      add :edited_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:messages, [:conversation_id, :inserted_at])

    # Existing CMS `posts` table is unrelated; social feed uses social_posts.
    create_if_not_exists table(:social_posts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :hub_entry_id, references(:hub_entries, on_delete: :delete_all)
      add :visibility, :string, null: false, default: "private"
      add :body, :text, null: false, default: ""
      add :public_slug, :string
      add :published_at, :utc_datetime
      add :revoked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:social_posts, [:user_id, :published_at])
    create_if_not_exists unique_index(:social_posts, [:public_slug])

    create_if_not_exists table(:follows) do
      add :follower_id, references(:users, on_delete: :delete_all), null: false
      add :followed_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:follows, [:follower_id, :followed_id])

    create_if_not_exists table(:user_blocks) do
      add :blocker_id, references(:users, on_delete: :delete_all), null: false
      add :blocked_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:user_blocks, [:blocker_id, :blocked_id])

    create_if_not_exists table(:match_profiles) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :headline, :string, default: ""
      add :offers, :text, default: ""
      add :seeks, :text, default: ""
      add :city, :string, default: ""
      add :tags, :string, default: ""
      add :discoverable, :boolean, default: false, null: false

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:match_profiles, [:user_id])
  end
end
