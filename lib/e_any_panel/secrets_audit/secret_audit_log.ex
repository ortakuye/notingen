defmodule EAnyPanel.SecretsAudit.SecretAuditLog do
  use Ecto.Schema
  import Ecto.Changeset

  schema "secret_audit_logs" do
    # user_id | agent_id
    field :actor, :string
    # list | create | reveal | update | delete | use
    field :action, :string
    # "env/path/name" — değil, sadece anahtar
    field :secret_ref, :string
    # "ui" | "agent" | "cron"
    field :source, :string
    # "success" | "denied" | "error"
    field :result, :string
    field :ip, :string

    timestamps()
  end

  def changeset(log, attrs) do
    log
    |> cast(attrs, [:actor, :action, :secret_ref, :source, :result, :ip])
    |> validate_required([:actor, :action, :secret_ref, :source, :result])
  end
end
