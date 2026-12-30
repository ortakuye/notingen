defmodule EAnyPanel.Blog.Post do
  use Ecto.Schema
  import Ecto.Changeset

  schema "blog_posts" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :site, EAnyPanel.Blog.Site, foreign_key: :blog_site_id
    belongs_to :hub_entry, EAnyPanel.HubEntry
    field :slug, :string
    field :title, :string
    field :excerpt, :string, default: ""
    field :body_html, :string, default: ""
    field :body_text, :string, default: ""
    field :tags, :string, default: ""
    field :media, :map, default: %{}
    field :cover_token, :string
    field :layout, :string, default: "text"
    field :status, :string, default: "published"
    field :published_at, :utc_datetime
    field :source_rev, :integer, default: 1

    timestamps(type: :utc_datetime)
  end

  def changeset(post, attrs) do
    post
    |> cast(attrs, [
      :user_id,
      :blog_site_id,
      :hub_entry_id,
      :slug,
      :title,
      :excerpt,
      :body_html,
      :body_text,
      :tags,
      :media,
      :cover_token,
      :layout,
      :status,
      :published_at,
      :source_rev
    ])
    |> validate_required([:user_id, :blog_site_id, :slug, :title, :status, :published_at])
    |> validate_inclusion(:status, ~w(published unpublished taken_down))
    |> validate_inclusion(:layout, ~w(text photo gallery video audio file link mixed))
    |> unique_constraint([:blog_site_id, :slug])
    |> unique_constraint(:hub_entry_id)
  end
end
