defmodule EAnyPanel.Providers.NativeVault do
  @moduledoc """
  Native vault provider. Never returns secrets. `request` creates an approval
  record for the human; AI must not receive password plaintext.
  """

  @behaviour EAnyPanel.Providers.Adapter

  alias EAnyPanel.{Audit, VaultRequests}

  def id, do: "native.vault"
  def label, do: "Native Vault / Vaultwarden link"
  def capabilities, do: ["password"]
  def operations, do: [:request, :list_pending]

  def handle(user_id, :request, args, meta) do
    case VaultRequests.create(user_id, args, meta) do
      {:ok, req} ->
        Audit.log(user_id, "vault_request", "vault_request", req.id, meta, %{
          action: req.action,
          title: req.title
        })

        {:ok,
         %{
           id: req.id,
           status: req.status,
           action: req.action,
           title: req.title,
           message: "Onay bekleniyor. Şifre değeri AI'ya döndürülmez.",
           vault_url: System.get_env("VAULTWARDEN_URL") || "https://vault.e-any.online"
         }}

      error ->
        error
    end
  end

  def handle(user_id, :list_pending, _args, _meta) do
    {:ok, VaultRequests.list_pending(user_id)}
  end

  def handle(_user_id, _op, _args, _meta), do: {:error, :unsupported_operation}
end
