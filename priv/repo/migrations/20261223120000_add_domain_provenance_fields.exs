defmodule EAnyPanel.Repo.Migrations.AddDomainProvenanceFields do
  use Ecto.Migration

  def change do
    alter table(:infra_domains) do
      add :contact_email, :string
      add :registrar_source, :string
      add :expires_source, :string
    end
  end
end
