defmodule EAnyPanel.Infra.DomainHost do
  use Ecto.Schema
  import Ecto.Changeset

  schema "infra_domain_hosts" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :domain, EAnyPanel.Infra.Domain
    belongs_to :host, EAnyPanel.Infra.Host

    timestamps(type: :utc_datetime)
  end

  def changeset(link, attrs) do
    link
    |> cast(attrs, [:domain_id, :host_id])
    |> validate_required([:domain_id, :host_id])
    |> unique_constraint([:domain_id, :host_id])
  end
end
