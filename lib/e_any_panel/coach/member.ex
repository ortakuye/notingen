defmodule EAnyPanel.Coach.Member do
  use Ecto.Schema
  import Ecto.Changeset

  @roles ~w(antrenor veli ogretmen kaptan arkadas oyuncu)

  schema "coach_members" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :roster, EAnyPanel.Coach.Roster
    field :linked_user_id, :integer
    field :name, :string
    field :jersey_no, :string
    field :group_label, :string
    field :note, :string
    field :role, :string, default: "oyuncu"
    field :last_activity_at, :utc_datetime
    has_many :assignments, EAnyPanel.Coach.Assignment

    timestamps(type: :utc_datetime)
  end

  def roles, do: @roles

  def changeset(member, attrs) do
    member
    |> cast(attrs, [:name, :jersey_no, :group_label, :note, :role, :last_activity_at])
    |> update_change(:name, &trim/1)
    |> update_change(:jersey_no, &blank_to_nil/1)
    |> update_change(:group_label, &blank_to_nil/1)
    |> update_change(:note, &blank_to_nil/1)
    |> validate_required([:name, :role])
    |> validate_length(:name, min: 1, max: 80)
    |> validate_length(:jersey_no, max: 8)
    |> validate_length(:group_label, max: 40)
    |> validate_length(:note, max: 200)
    |> validate_inclusion(:role, @roles)
    |> unique_constraint([:roster_id, :linked_user_id],
      name: :coach_members_roster_linked_user_index
    )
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
