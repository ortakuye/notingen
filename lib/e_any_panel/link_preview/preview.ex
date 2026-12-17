defmodule EAnyPanel.LinkPreview.Preview do
  use Ecto.Schema
  import Ecto.Changeset

  schema "link_previews" do
    field :url, :string
    field :url_hash, :string
    field :domain, :string
    field :title, :string
    field :description, :string
    field :image_url, :string
    field :favicon_url, :string
    field :status, :string, default: "ok"
    field :fetched_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(preview, attrs) do
    preview
    |> cast(attrs, [
      :url,
      :url_hash,
      :domain,
      :title,
      :description,
      :image_url,
      :favicon_url,
      :status,
      :fetched_at
    ])
    |> validate_required([:url, :url_hash])
    |> unique_constraint(:url_hash)
  end
end
