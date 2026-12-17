defmodule EAnyPanel.Repo.Migrations.MessagingUpgrade do
  use Ecto.Migration

  def change do
    alter table(:conversation_members) do
      add :pinned, :boolean, default: false, null: false
      add :muted, :boolean, default: false, null: false
      add :role, :string, default: "member"
      add :last_seen_at, :utc_datetime
    end

    alter table(:messages) do
      add :reply_to_id, references(:messages, on_delete: :nilify_all)
      add :deleted_at, :utc_datetime
      add :media_kind, :string
      add :media_url, :string
      add :media_thumb_url, :string
      add :media_meta, :map, default: %{}
      add :forwarded_from_id, references(:messages, on_delete: :nilify_all)
    end

    create index(:messages, [:reply_to_id])
    create index(:messages, [:conversation_id, :deleted_at])

    create table(:message_reactions) do
      add :message_id, references(:messages, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :emoji, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:message_reactions, [:message_id, :user_id, :emoji])
    create index(:message_reactions, [:message_id])

    create table(:messaging_spaces) do
      add :name, :string, null: false
      add :slug, :string, null: false
      add :owner_id, references(:users, on_delete: :delete_all), null: false
      add :invite_token, :string
      add :private, :boolean, default: true, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:messaging_spaces, [:slug])
    create unique_index(:messaging_spaces, [:invite_token])

    create table(:messaging_space_members) do
      add :space_id, references(:messaging_spaces, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :role, :string, default: "member"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:messaging_space_members, [:space_id, :user_id])

    alter table(:conversations) do
      add :space_id, references(:messaging_spaces, on_delete: :nilify_all)
      add :channel_slug, :string
    end

    create index(:conversations, [:space_id])

    create table(:user_presence_state) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :last_seen_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:user_presence_state, [:user_id])
  end
end
