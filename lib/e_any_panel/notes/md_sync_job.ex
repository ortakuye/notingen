defmodule EAnyPanel.Notes.MdSyncJob do
  use Ecto.Schema
  import Ecto.Changeset

  schema "md_sync_jobs" do
    belongs_to :user, EAnyPanel.Accounts.User

    field :note_uid, Ecto.UUID
    field :operation, :string
    field :target, :string
    field :payload, :map, default: %{}
    field :status, :string, default: "pending"
    field :attempts, :integer, default: 0
    field :last_error, :string
    field :next_retry_at, :utc_datetime
    field :idempotency_key, :string

    timestamps(type: :utc_datetime)
  end

  def changeset(job, attrs) do
    job
    |> cast(attrs, [
      :user_id,
      :note_uid,
      :operation,
      :target,
      :payload,
      :status,
      :attempts,
      :last_error,
      :next_retry_at,
      :idempotency_key
    ])
    |> validate_required([:user_id, :note_uid, :operation, :target, :idempotency_key, :status])
    |> validate_inclusion(:status, ~w(pending running done error cancelled))
    |> unique_constraint(:idempotency_key, name: :md_sync_jobs_user_id_idempotency_key_index)
  end
end
