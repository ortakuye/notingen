defmodule EAnyPanel.SkillPath.Log do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_logs" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :pack_id, :string
    field :focus, :string, default: ""
    field :duration_min, :integer, default: 0
    field :energy, :integer, default: 3
    field :note, :string, default: ""
    field :environment, :string, default: ""
    field :source, :string, default: "quick"
    field :move_id, :string
    field :xp_awarded, :integer, default: 0
    field :note_id, :integer
    field :message_id, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(log, attrs) do
    log
    |> cast(attrs, [
      :pack_id,
      :focus,
      :duration_min,
      :energy,
      :note,
      :environment,
      :source,
      :move_id,
      :xp_awarded,
      :note_id,
      :message_id
    ])
    |> validate_required([:pack_id, :duration_min, :source])
    |> validate_number(:duration_min, greater_than: 0, less_than_or_equal_to: 240)
    |> validate_number(:energy, greater_than_or_equal_to: 1, less_than_or_equal_to: 5)
    |> validate_length(:note, max: 500)
    |> validate_inclusion(:source, ~w(quick session move challenge))
  end
end
