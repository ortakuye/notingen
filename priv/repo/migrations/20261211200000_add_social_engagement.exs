defmodule EAnyPanel.Repo.Migrations.AddSocialEngagement do
  use Ecto.Migration

  def change do
    create_if_not_exists unique_index(:social_posts, [:hub_entry_id])

    create_if_not_exists table(:post_likes) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :social_post_id, references(:social_posts, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:post_likes, [:user_id, :social_post_id])

    create_if_not_exists table(:post_comments) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :social_post_id, references(:social_posts, on_delete: :delete_all), null: false
      add :body, :text, null: false, default: ""

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:post_comments, [:social_post_id, :inserted_at])

    create_if_not_exists table(:match_intents) do
      add :from_user_id, references(:users, on_delete: :delete_all), null: false
      add :to_user_id, references(:users, on_delete: :delete_all), null: false
      add :status, :string, null: false, default: "pending"
      add :reason, :string, default: ""

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:match_intents, [:from_user_id, :to_user_id])
  end
end
