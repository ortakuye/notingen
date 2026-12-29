defmodule EAnyPanel.Akis.Feed do
  use Ecto.Schema
  import Ecto.Changeset

  schema "akis_feeds" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :url, :string
    field :title, :string, default: ""
    field :last_fetched_at, :utc_datetime
    field :last_error, :string, default: ""
    field :status, :string, default: "ok"

    timestamps(type: :utc_datetime)
  end

  def changeset(feed, attrs) do
    feed
    |> cast(attrs, [:url, :title, :last_fetched_at, :last_error, :status])
    |> validate_required([:url])
    |> validate_length(:url, max: 2000)
    |> validate_length(:title, max: 250)
    |> validate_inclusion(:status, ~w(ok error))
    |> unique_constraint([:user_id, :url])
  end
end
