defmodule EAnyPanel.Social.Like do
  use Ecto.Schema
  import Ecto.Changeset

  schema "post_likes" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :social_post, EAnyPanel.Social.Post

    timestamps(type: :utc_datetime)
  end

  def changeset(like, attrs) do
    like
    |> cast(attrs, [:user_id, :social_post_id])
    |> validate_required([:user_id, :social_post_id])
    |> unique_constraint([:user_id, :social_post_id])
  end
end
