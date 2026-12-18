defmodule EAnyPanel.Repo.Migrations.UniqueInfraDomainsNoteId do
  use Ecto.Migration

  def change do
    create unique_index(:infra_domains, [:note_id],
             where: "note_id IS NOT NULL",
             name: :infra_domains_note_id_index
           )
  end
end
