defmodule EAnyPanel.Providers.NativeVault do
  @moduledoc """
  NOTINGEN native vault provider. `request` creates an approval card;
  never returns secrets to AI/MCP responses.
  """

  @behaviour EAnyPanel.Providers.Adapter

  alias EAnyPanel.VaultRequests

  def id, do: "notingen.vault"
  def label, do: "NOTINGEN Vault"
  def capabilities, do: ["password"]
  def operations, do: [:request, :list_pending, :status]

  def handle(user_id, :request, args, meta) do
    case VaultRequests.create(user_id, args, meta) do
      {:ok, req} ->
        {:ok,
         %{
           id: req.id,
           status: req.status,
           title: req.title,
           scope: req.scope,
           delivery_mode: req.delivery_mode,
           expires_at: req.expires_at,
           flagged_external: req.flagged_external,
           message:
             "NOTINGEN onay bekleniyor. Şifre bu yanıtta yok; Onaylar ekranından onaylayın.",
           approvals_path: "/admin/approvals"
         }}

      error ->
        error
    end
  end

  def handle(user_id, :list_pending, _args, _meta) do
    {:ok, VaultRequests.list_pending(user_id)}
  end

  def handle(user_id, :status, %{"id" => id}, _meta) do
    case VaultRequests.get(user_id, id) do
      {:ok, req} ->
        pub = VaultRequests.public(req)

        # After approval, brokered grant_token is only returned once at approve time to the human UI —
        # MCP status never includes secrets or grant raw tokens.
        {:ok, Map.drop(pub, [])}

      error ->
        error
    end
  end

  def handle(_user_id, _op, _args, _meta), do: {:error, :unsupported_operation}
end
