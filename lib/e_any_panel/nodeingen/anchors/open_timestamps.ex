defmodule EAnyPanel.Nodeingen.Anchors.OpenTimestamps do
  @behaviour EAnyPanel.Nodeingen.Anchor

  @calendar "https://a.pool.opentimestamps.org/digest"

  def id, do: "opentimestamps"

  def anchor(root_hash, opts) when is_binary(root_hash) do
    url = Map.get(opts, "calendar_url") || @calendar

    with {:ok, digest} <- decode_hash(root_hash),
         {:ok, %{status: status, body: body}} when status in 200..299 <-
           Req.post(url,
             body: digest,
             headers: [{"content-type", "application/x-www-form-urlencoded"}],
             receive_timeout: 8_000,
             retry: false
           ) do
      {:ok,
       %{
         "adapter" => "opentimestamps",
         "root_hash" => root_hash,
         "calendar" => url,
         "receipt_sha256" => EAnyPanel.Nodeingen.Canonical.hash_bytes(body || "")
       }}
    else
      {:ok, %{status: status}} -> {:error, {:http, status}}
      {:error, reason} -> {:error, reason}
      other -> {:error, other}
    end
  end

  defp decode_hash(hex) do
    case Base.decode16(hex, case: :mixed) do
      {:ok, bin} when byte_size(bin) == 32 -> {:ok, bin}
      _ -> {:error, :invalid_hash}
    end
  end
end
