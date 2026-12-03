defmodule EAnyPanel.Repo.Migrations.EnsureUserRoles do
  use Ecto.Migration

  def up do
    execute "ALTER TABLE users ADD COLUMN IF NOT EXISTS role varchar(255) NOT NULL DEFAULT 'viewer'"
    execute "ALTER TABLE users ADD COLUMN IF NOT EXISTS allowed_tabs text NOT NULL DEFAULT '[]'"
  end

  # Existing installations may already own these columns; rollback must preserve them.
  def down, do: :ok
end
