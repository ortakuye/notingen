defmodule EAnyPanel.Repo.Migrations.CreateCoachRosters do
  use Ecto.Migration

  def change do
    create table(:coach_rosters) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :activity_slug, :string, null: false
      add :track_slug, :string, null: false, default: ""
      add :name, :string, null: false, default: "Takımım"
      add :role, :string, null: false, default: "antrenor"
      add :invite_code, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:coach_rosters, [:user_id, :activity_slug, :track_slug])
    create unique_index(:coach_rosters, [:invite_code])
    create index(:coach_rosters, [:user_id, :activity_slug])

    create table(:coach_members) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :roster_id, references(:coach_rosters, on_delete: :delete_all), null: false
      add :linked_user_id, references(:users, on_delete: :nilify_all)
      add :name, :string, null: false
      add :jersey_no, :string
      add :group_label, :string
      add :note, :string
      add :role, :string, null: false, default: "oyuncu"
      add :last_activity_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:coach_members, [:roster_id])
    create index(:coach_members, [:user_id, :roster_id])

    create unique_index(:coach_members, [:roster_id, :linked_user_id],
             where: "linked_user_id IS NOT NULL",
             name: :coach_members_roster_linked_user_index
           )

    create table(:coach_assignments) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :roster_id, references(:coach_rosters, on_delete: :delete_all), null: false
      add :member_id, references(:coach_members, on_delete: :delete_all), null: false
      add :activity_slug, :string, null: false
      add :track_slug, :string, null: false, default: ""
      add :batch_uid, :string, null: false
      add :title, :string, null: false
      add :move_ids, {:array, :string}, null: false, default: []
      add :due_on, :date
      add :coach_note, :string
      add :status, :string, null: false, default: "pending"
      add :feedback, :string
      add :note_id, references(:hub_entries, on_delete: :nilify_all)
      add :completed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:coach_assignments, [:batch_uid, :member_id])
    create index(:coach_assignments, [:roster_id, :batch_uid])
    create index(:coach_assignments, [:member_id, :status])
    create index(:coach_assignments, [:user_id, :activity_slug])
  end
end
