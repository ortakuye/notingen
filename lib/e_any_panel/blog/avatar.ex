defmodule EAnyPanel.Blog.Avatar do
  use Ecto.Schema
  import Ecto.Changeset

  schema "blog_avatars" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :token, :string
    field :content_type, :string
    field :byte_size, :integer
    field :relpath, :string

    timestamps(type: :utc_datetime)
  end

  def changeset(avatar, attrs) do
    avatar
    |> cast(attrs, [:user_id, :token, :content_type, :byte_size, :relpath])
    |> validate_required([:user_id, :token, :content_type, :byte_size, :relpath])
    |> unique_constraint(:user_id)
    |> unique_constraint(:token)
  end
end
