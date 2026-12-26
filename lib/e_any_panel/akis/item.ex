defmodule EAnyPanel.Akis.Item do
  use Ecto.Schema
  import Ecto.Changeset

  schema "akis_items" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :feed, EAnyPanel.Akis.Feed
    belongs_to :hub_entry, EAnyPanel.HubEntry
    field :source, :string, default: "pin"
    field :guid, :string, default: ""
    field :url, :string
    field :title, :string, default: ""
    field :body, :string, default: ""
    field :image_url, :string
    field :domain, :string
    field :favicon_url, :string
    field :tags, :string, default: ""
    field :category, :string, default: "Not"
    field :personal_note, :string, default: ""
    field :vote_count, :integer, default: 0
    field :published_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(item, attrs) do
    item
    |> cast(attrs, [
      :feed_id,
      :hub_entry_id,
      :source,
      :guid,
      :url,
      :title,
      :body,
      :image_url,
      :domain,
      :favicon_url,
      :tags,
      :category,
      :personal_note,
      :vote_count,
      :published_at
    ])
    |> validate_required([:source, :title])
    |> validate_inclusion(:source, ~w(rss pin note share))
    |> validate_inclusion(:category, ~w(Fikir Uygulama Oyun Video Senaryo Not))
    |> validate_length(:title, max: 250)
    |> validate_length(:body, max: 8000)
    |> validate_length(:tags, max: 250)
    |> validate_length(:personal_note, max: 2000)
    |> unique_constraint([:user_id, :feed_id, :guid], name: :akis_items_feed_guid_index)
  end
end
