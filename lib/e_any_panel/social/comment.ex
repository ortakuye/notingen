defmodule EAnyPanel.Social.Comment do
  use Ecto.Schema
  import Ecto.Changeset

  schema "post_comments" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :social_post, EAnyPanel.Social.Post
    field :body, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def changeset(comment, attrs) do
    comment
    |> cast(attrs, [:user_id, :social_post_id, :body])
    |> validate_required([:user_id, :social_post_id, :body])
    |> validate_length(:body, min: 1, max: 2000)
  end
end
