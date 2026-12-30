defmodule EAnyPanel.Repo.Migrations.CreateBlogs do
  use Ecto.Migration

  def change do
    create table(:blog_sites) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :handle, :string, null: false
      add :display_name, :string, null: false, default: ""
      add :bio, :string, null: false, default: ""
      add :links, :text, null: false, default: ""
      add :avatar_token, :string
      add :status, :string, null: false, default: "active"
      add :custom_domain, :string
      add :domain_token, :string
      add :domain_verified_at, :utc_datetime
      add :domain_checked_at, :utc_datetime
      add :domain_status, :string, null: false, default: "none"
      add :cache_rev, :integer, null: false, default: 1

      timestamps(type: :utc_datetime)
    end

    create unique_index(:blog_sites, [:user_id])
    create unique_index(:blog_sites, [:handle])
    create unique_index(:blog_sites, [:custom_domain], where: "custom_domain IS NOT NULL")
    create index(:blog_sites, [:status])

    create table(:note_media) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :hub_entry_id, references(:hub_entries, on_delete: :delete_all), null: false
      add :token, :string, null: false
      add :kind, :string, null: false
      add :content_type, :string, null: false
      add :byte_size, :integer, null: false
      add :relpath, :string, null: false
      add :original_filename, :string, null: false, default: ""
      add :alt, :string, null: false, default: ""
      add :caption, :string, null: false, default: ""
      add :position, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create unique_index(:note_media, [:token])
    create index(:note_media, [:hub_entry_id, :position])
    create index(:note_media, [:user_id])

    create table(:blog_posts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :blog_site_id, references(:blog_sites, on_delete: :delete_all), null: false
      add :hub_entry_id, references(:hub_entries, on_delete: :nilify_all)
      add :slug, :string, null: false
      add :title, :string, null: false
      add :excerpt, :string, null: false, default: ""
      add :body_html, :text, null: false, default: ""
      add :body_text, :text, null: false, default: ""
      add :tags, :string, null: false, default: ""
      add :media, :map, null: false, default: %{}
      add :cover_token, :string
      add :layout, :string, null: false, default: "text"
      add :status, :string, null: false, default: "published"
      add :published_at, :utc_datetime, null: false
      add :source_rev, :integer, null: false, default: 1

      timestamps(type: :utc_datetime)
    end

    create unique_index(:blog_posts, [:blog_site_id, :slug])
    create unique_index(:blog_posts, [:hub_entry_id], where: "hub_entry_id IS NOT NULL")
    create index(:blog_posts, [:blog_site_id, :status, :published_at])
    create index(:blog_posts, [:user_id, :status])

    create table(:blog_reports) do
      add :blog_site_id, references(:blog_sites, on_delete: :delete_all), null: false
      add :blog_post_id, references(:blog_posts, on_delete: :nilify_all)
      add :reason, :string, null: false
      add :detail, :string, null: false, default: ""
      add :status, :string, null: false, default: "open"

      timestamps(type: :utc_datetime)
    end

    create index(:blog_reports, [:status, :inserted_at])
    create index(:blog_reports, [:blog_site_id])
  end
end
