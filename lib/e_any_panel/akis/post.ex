defmodule EAnyPanel.Akis.Post do
  use Ecto.Schema
  import Ecto.Changeset

  schema "akis_posts" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :item, EAnyPanel.Akis.Item
    belongs_to :hub_entry, EAnyPanel.HubEntry
    field :title, :string, default: ""
    field :body, :string, default: ""
    field :url, :string
    field :image_url, :string
    field :domain, :string
    field :favicon_url, :string
    field :tags, :string, default: ""
    field :category, :string, default: "Not"
    field :vote_count, :integer, default: 0
    field :published_at, :utc_datetime
    field :revoked_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(post, attrs) do
    post
    |> cast(attrs, [
      :item_id,
      :hub_entry_id,
      :title,
      :body,
      :url,
      :image_url,
      :domain,
      :favicon_url,
      :tags,
      :category,
      :vote_count,
      :published_at,
      :revoked_at
    ])
    |> validate_required([:title, :published_at])
    |> validate_inclusion(:category, ~w(Fikir Uygulama Oyun Video Senaryo Not))
    |> validate_length(:title, max: 250)
    |> validate_length(:body, max: 8000)
    |> validate_length(:tags, max: 250)
  end
end
