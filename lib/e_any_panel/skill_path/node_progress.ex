defmodule EAnyPanel.SkillPath.NodeProgress do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_node_progress" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :pack_id, :string
    field :node_id, :string
    field :status, :string, default: "open"
    field :badge, :string, default: "none"
    field :practice_count, :integer, default: 0
    field :best_score, :integer, default: 0
    field :completed_at, :utc_datetime
    field :needs_practice, :boolean, default: false
    field :struggle_count, :integer, default: 0
    field :mastery_stars, :integer, default: 0
    field :next_reminder_at, :utc_datetime
    field :reminder_interval_days, :integer, default: 1
    field :target_reps, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :pack_id,
      :node_id,
      :status,
      :badge,
      :practice_count,
      :best_score,
      :completed_at,
      :needs_practice,
      :struggle_count,
      :mastery_stars,
      :next_reminder_at,
      :reminder_interval_days,
      :target_reps
    ])
    |> validate_required([:pack_id, :node_id, :status, :badge])
    |> validate_inclusion(:status, ~w(open done))
    |> validate_inclusion(:badge, ~w(none bronze silver gold))
    |> validate_number(:mastery_stars, greater_than_or_equal_to: 0, less_than_or_equal_to: 3)
    |> validate_inclusion(:reminder_interval_days, [1, 2, 3])
    |> validate_number(:target_reps, greater_than: 0)
    |> unique_constraint([:user_id, :pack_id, :node_id])
  end
end
