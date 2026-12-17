defmodule EAnyPanel.Social.Post do
  use Ecto.Schema
  import Ecto.Changeset

  schema "social_posts" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :hub_entry, EAnyPanel.HubEntry
    field :visibility, :string, default: "private"
    field :body, :string, default: ""
    field :public_slug, :string
    field :published_at, :utc_datetime
    field :revoked_at, :utc_datetime
    has_many :likes, EAnyPanel.Social.Like, foreign_key: :social_post_id
    has_many :comments, EAnyPanel.Social.Comment, foreign_key: :social_post_id

    timestamps(type: :utc_datetime)
  end

  def changeset(post, attrs) do
    post
    |> cast(attrs, [:hub_entry_id, :visibility, :body, :public_slug, :published_at, :revoked_at])
    |> validate_required([:visibility, :body])
    |> validate_inclusion(:visibility, ~w(private followers public))
  end
end
