defmodule EAnyPanel.SkillPath.Settings do
  use Ecto.Schema
  import Ecto.Changeset

  schema "skill_path_settings" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :active_pack_id, :string, default: "football"

    timestamps(type: :utc_datetime)
  end

  def changeset(settings, attrs) do
    settings
    |> cast(attrs, [:active_pack_id])
    |> validate_required([:active_pack_id])
    |> unique_constraint(:user_id)
  end
end
