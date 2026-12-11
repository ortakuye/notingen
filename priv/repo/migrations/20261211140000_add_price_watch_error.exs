defmodule EAnyPanel.Repo.Migrations.AddPriceWatchError do
  use Ecto.Migration

  def change do
    alter table(:tracked_products) do
      add :last_error, :string
    end
  end
end
