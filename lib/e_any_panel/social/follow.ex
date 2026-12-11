defmodule EAnyPanel.Social.Follow do
  use Ecto.Schema
  import Ecto.Changeset

  schema "follows" do
    belongs_to :follower, EAnyPanel.Accounts.User, foreign_key: :follower_id
    belongs_to :followed, EAnyPanel.Accounts.User, foreign_key: :followed_id

    timestamps(type: :utc_datetime)
  end

  def changeset(follow, attrs) do
    follow
    |> cast(attrs, [:follower_id, :followed_id])
    |> validate_required([:follower_id, :followed_id])
    |> unique_constraint([:follower_id, :followed_id])
  end
end
