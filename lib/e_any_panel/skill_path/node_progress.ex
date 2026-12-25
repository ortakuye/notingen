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
      :completed_at
    ])
    |> validate_required([:pack_id, :node_id, :status, :badge])
    |> validate_inclusion(:status, ~w(open done))
    |> validate_inclusion(:badge, ~w(none bronze silver gold))
    |> unique_constraint([:user_id, :pack_id, :node_id])
  end
end
