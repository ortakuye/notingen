defmodule EAnyPanel.Coach.Assignment do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(pending done struggled)

  schema "coach_assignments" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :roster, EAnyPanel.Coach.Roster
    belongs_to :member, EAnyPanel.Coach.Member
    field :activity_slug, :string
    field :track_slug, :string, default: ""
    field :batch_uid, :string
    field :title, :string
    field :move_ids, {:array, :string}, default: []
    field :due_on, :date
    field :coach_note, :string
    field :status, :string, default: "pending"
    field :feedback, :string
    field :note_id, :integer
    field :completed_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses

  def changeset(assignment, attrs) do
    assignment
    |> cast(attrs, [
      :activity_slug,
      :track_slug,
      :batch_uid,
      :title,
      :move_ids,
      :due_on,
      :coach_note,
      :status,
      :feedback,
      :note_id,
      :completed_at
    ])
    |> update_change(:title, &trim/1)
    |> update_change(:coach_note, &blank_to_nil/1)
    |> update_change(:feedback, &blank_to_nil/1)
    |> validate_required([:activity_slug, :batch_uid, :title, :status])
    |> validate_length(:title, min: 1, max: 200)
    |> validate_length(:coach_note, max: 200)
    |> validate_length(:feedback, max: 200)
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint([:batch_uid, :member_id])
  end

  defp trim(nil), do: nil
  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(value), do: value

  defp blank_to_nil(nil), do: nil

  defp blank_to_nil(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp blank_to_nil(value), do: value
end
