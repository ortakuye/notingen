defmodule EAnyPanel.Matchmaking.Profile do
  use Ecto.Schema
  import Ecto.Changeset

  schema "match_profiles" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :headline, :string, default: ""
    field :offers, :string, default: ""
    field :seeks, :string, default: ""
    field :city, :string, default: ""
    field :tags, :string, default: ""
    field :discoverable, :boolean, default: false

    timestamps(type: :utc_datetime)
  end

  def changeset(profile, attrs) do
    profile
    |> cast(attrs, [:headline, :offers, :seeks, :city, :tags, :discoverable])
    |> validate_length(:headline, max: 120)
    |> validate_length(:offers, max: 2000)
    |> validate_length(:seeks, max: 2000)
  end
end
