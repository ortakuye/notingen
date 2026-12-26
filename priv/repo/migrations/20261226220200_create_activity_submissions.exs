defmodule EAnyPanel.Repo.Migrations.CreateActivitySubmissions do
  use Ecto.Migration

  def up do
    create table(:activity_submissions) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :activity_slug, :string, null: false
      add :pack_id, :string, null: false
      add :track_slug, :string
      add :drill_id, :string, null: false
      add :node_id, :string
      add :media_kind, :string
      add :media_relpath, :string
      add :media_url, :string
      add :player_note, :string, null: false, default: ""
      add :status, :string, null: false, default: "pending"
      add :stars, :integer
      add :reviewer_kind, :string
      add :reviewer_role, :string
      add :reviewer_name, :string, null: false, default: ""
      add :feedback, :string, null: false, default: ""
      add :reviewer_user_id, references(:users, on_delete: :nilify_all)
      add :note_id, references(:hub_entries, on_delete: :nilify_all)
      add :message_id, :integer
      add :conversation_id, :integer
      add :content_type, :string
      add :byte_size, :integer
      add :original_filename, :string
      add :legacy_attempt_id, :integer
      add :ai_requested_at, :utc_datetime
      add :reviewed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:activity_submissions, [:user_id, :status])
    create index(:activity_submissions, [:reviewer_user_id, :status])
    create index(:activity_submissions, [:activity_slug, :status])
    create index(:activity_submissions, [:user_id, :activity_slug, :status])
    create unique_index(:activity_submissions, [:legacy_attempt_id])

    execute("""
    INSERT INTO activity_submissions (
      user_id, activity_slug, pack_id, track_slug, drill_id, node_id,
      media_kind, media_relpath, media_url, player_note, status, feedback,
      reviewer_user_id, note_id, message_id, conversation_id, legacy_attempt_id,
      inserted_at, updated_at
    )
    SELECT
      a.user_id,
      CASE a.pack_id
        WHEN 'football' THEN 'futbol'
        WHEN 'chess' THEN 'satranc'
        ELSE a.pack_id
      END,
      a.pack_id,
      'genel',
      a.move_id,
      a.move_id,
      CASE
        WHEN a.video_relpath IS NOT NULL AND a.video_relpath <> '' AND
             (a.video_relpath ILIKE '%.jpg' OR a.video_relpath ILIKE '%.jpeg' OR
              a.video_relpath ILIKE '%.png' OR a.video_relpath ILIKE '%.webp')
          THEN 'upload_photo'
        WHEN a.video_relpath IS NOT NULL AND a.video_relpath <> ''
          THEN 'upload_video'
        WHEN a.video_url IS NOT NULL AND a.video_url <> ''
          THEN 'youtube_url'
        ELSE NULL
      END,
      a.video_relpath,
      a.video_url,
      '',
      CASE a.status
        WHEN 'passed' THEN 'approved'
        WHEN 'retry' THEN 'retry_needed'
        ELSE a.status
      END,
      COALESCE(a.feedback, ''),
      a.reviewer_user_id,
      a.note_id,
      a.message_id,
      a.conversation_id,
      a.id,
      a.inserted_at,
      a.updated_at
    FROM skill_path_attempts a
    """)
  end

  def down do
    drop table(:activity_submissions)
  end
end
