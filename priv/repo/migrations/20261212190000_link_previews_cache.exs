defmodule EAnyPanel.Repo.Migrations.LinkPreviewsCache do
  use Ecto.Migration

  def change do
    create table(:link_previews) do
      add :url, :string, null: false
      add :url_hash, :string, null: false
      add :domain, :string
      add :title, :string
      add :description, :string
      add :image_url, :string
      add :favicon_url, :string
      add :status, :string, default: "ok"
      add :fetched_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:link_previews, [:url_hash])
    create index(:link_previews, [:domain])
  end
end
