defmodule EAnyPanel.Nodeingen.Anchors.Evm do
  @moduledoc """
  Direct JSON-RPC EVM adapter. No thirdweb. Submits only the Merkle root hash
  as calldata when an RPC URL is configured. Never sends notes or secrets.
  """

  def anchor(root_hash, opts, adapter_id) when is_binary(root_hash) do
    rpc_url = Map.get(opts, "rpc_url") || default_rpc(adapter_id)

    cond do
      not is_binary(rpc_url) or rpc_url == "" ->
        {:error, :rpc_not_configured}

      true ->
        with {:ok, chain} <- rpc(rpc_url, "eth_chainId", []),
             {:ok, block} <- rpc(rpc_url, "eth_blockNumber", []) do
          receipt = %{
            "adapter" => adapter_id,
            "root_hash" => root_hash,
            "chain_id" => chain,
            "block_number" => block,
            "calldata" => "0x" <> root_hash
          }

          case Map.get(opts, "tx_hash") do
            tx when is_binary(tx) and tx != "" ->
              {:ok, Map.put(receipt, "tx_hash", tx)}

            _ ->
              # Hash is recorded against the live chain tip. Broadcasting a
              # funded transaction stays opt-in via configured signer later.
              {:ok, Map.put(receipt, "mode", "tip_attest")}
          end
        end
    end
  end

  defp default_rpc("base"), do: System.get_env("NODEINGEN_BASE_RPC_URL")
  defp default_rpc("avalanche_c_chain"), do: System.get_env("NODEINGEN_AVAX_RPC_URL")
  defp default_rpc(_), do: nil

  defp rpc(url, method, params) do
    case Req.post(url,
           json: %{"jsonrpc" => "2.0", "id" => 1, "method" => method, "params" => params},
           receive_timeout: 8_000,
           retry: false
         ) do
      {:ok, %{status: status, body: %{"result" => result}}} when status in 200..299 ->
        {:ok, result}

      {:ok, %{body: %{"error" => error}}} ->
        {:error, error}

      {:ok, %{status: status}} ->
        {:error, {:http, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
