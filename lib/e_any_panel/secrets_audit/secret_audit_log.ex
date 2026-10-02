defmodule EAnyPanel.SecretsAudit.SecretAuditLog do
  use Ecto.Schema
  import Ecto.Changeset

  schema "secret_audit_logs" do
    field :actor, :string       # user_id | agent_id
    field :action, :string      # list | create | reveal | update | delete | use
    field :secret_ref, :string  # "env/path/name" — değil, sadece anahtar
    field :source, :string      # "ui" | "agent" | "cron"
    field :result, :string      # "success" | "denied" | "error"
    field :ip, :string

    timestamps()
  end

  def changeset(log, attrs) do
    log
    |> cast(attrs, [:actor, :action, :secret_ref, :source, :result, :ip])
    |> validate_required([:actor, :action, :secret_ref, :source, :result])
  end
end