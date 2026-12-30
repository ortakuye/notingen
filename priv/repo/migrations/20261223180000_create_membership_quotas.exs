defmodule EAnyPanel.Repo.Migrations.CreateMembershipQuotas do
  use Ecto.Migration

  def change do
    create table(:membership_quota_providers) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :provider, :string, null: false
      add :auto_status, :string, null: false, default: "unchecked"
      add :auto_detail, :string, null: false, default: ""
      add :last_checked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:membership_quota_providers, [:user_id, :provider])

    create table(:membership_quota_windows) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :provider, :string, null: false
      add :window_key, :string, null: false
      add :label, :string, null: false, default: ""
      add :kind, :string, null: false, default: "included"
      add :remaining_percent, :float
      add :remaining_amount, :string
      add :remaining_unit, :string
      add :resets_at, :utc_datetime
      add :timezone, :string, null: false, default: "Europe/Istanbul"
      add :value_source, :string, null: false, default: "none"
      add :notes, :string, null: false, default: ""
      add :last_value_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:membership_quota_windows, [:user_id, :provider, :window_key])
    create index(:membership_quota_windows, [:user_id, :resets_at])
  end
end
