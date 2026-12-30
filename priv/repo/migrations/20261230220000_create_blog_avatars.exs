defmodule EAnyPanel.Repo.Migrations.CreateBlogAvatars do
  use Ecto.Migration

  def change do
    create table(:blog_avatars) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :token, :string, null: false
      add :content_type, :string, null: false
      add :byte_size, :integer, null: false
      add :relpath, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:blog_avatars, [:user_id])
    create unique_index(:blog_avatars, [:token])
  end
end
