defmodule EAnyPanel.SkillPath.MetricSample do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_metric_samples" do
    belongs_to :profile, EAnyPanel.SkillPath.Profile
    field :recorded_at, :utc_datetime
    field :metrics, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  def changeset(sample, attrs) do
    sample
    |> cast(attrs, [:recorded_at, :metrics, :profile_id])
    |> validate_required([:recorded_at, :metrics, :profile_id])
  end
end
