defmodule EAnyPanel.Coach.Roster do
  use Ecto.Schema
  import Ecto.Changeset

  @roles ~w(antrenor veli ogretmen kaptan arkadas oyuncu)

  schema "coach_rosters" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :activity_slug, :string
    field :track_slug, :string, default: ""
    field :name, :string, default: "Takımım"
    field :role, :string, default: "antrenor"
    field :invite_code, :string
    has_many :members, EAnyPanel.Coach.Member

    timestamps(type: :utc_datetime)
  end

  def roles, do: @roles

  def changeset(roster, attrs) do
    roster
    |> cast(attrs, [:activity_slug, :track_slug, :name, :role, :invite_code])
    |> validate_required([:activity_slug, :name, :role, :invite_code])
    |> validate_length(:name, min: 1, max: 80)
    |> validate_length(:activity_slug, min: 1, max: 40)
    |> validate_length(:track_slug, max: 40)
    |> validate_inclusion(:role, @roles)
    |> unique_constraint([:user_id, :activity_slug, :track_slug])
    |> unique_constraint(:invite_code)
  end
end
