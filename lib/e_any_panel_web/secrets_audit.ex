defmodule EAnyPanelWeb.SecretsAudit do
  @moduledoc """
  Secret erişim denetim günlüğü.

  - secret_value ASLA loglanmaz, DB'ye yazılmaz, telemetry'ye konmaz.
  - user_id (panel kullanıcısı) veya agent_id (ajan kimliği) kaydedilir.
  - source: :ui (LiveView) | :agent (REST) | :cron | :import.
  - result: :success | :denied | :error.
  """
  require Logger
  import Ecto.Query

  import Ecto.Changeset

  alias EAnyPanel.Repo
  alias EAnyPanel.SecretsAudit.SecretAuditLog

  def log(attrs) when is_map(attrs) do
    actor = Map.fetch!(attrs, :actor)
    action = Map.fetch!(attrs, :action)
    secret_ref = Map.fetch!(attrs, :secret_ref)
    source = Map.fetch!(attrs, :source)
    result = Map.fetch!(attrs, :result)
    ip = Map.get(attrs, :ip)

    %SecretAuditLog{}
    |> cast(
      %{
        actor: actor,
        action: action,
        secret_ref: secret_ref,
        source: source,
        result: result,
        ip: ip
      },
      [:actor, :action, :secret_ref, :source, :result, :ip]
    )
    |> Repo.insert()
    |> case do
      {:ok, _} = ok ->
        ok

      {:error, reason} ->
        Logger.error("SecretsAudit write failed: \#{inspect(reason)}")
        {:error, reason}
    end
  end

  def recent(limit \\ 100) do
    Repo.all(from l in SecretAuditLog, order_by: [desc: l.inserted_at], limit: ^limit)
  end
end
