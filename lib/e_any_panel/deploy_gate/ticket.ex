defmodule EAnyPanel.DeployGate.Ticket do
  @moduledoc """
  HMAC-SHA256 approval tickets bound to request id, jti, commit SHA, branch, and expiry.
  """

  @prefix "v1"

  def sign(secret, claims) when is_binary(secret) and is_map(claims) do
    payload = encode_payload(claims)
    mac = hmac(secret, payload)
    @prefix <> "." <> b64(payload) <> "." <> b64(mac)
  end

  def verify(secret, ticket, expected_sha \\ nil)

  def verify(secret, ticket, expected_sha) when is_binary(secret) and is_binary(ticket) do
    with {:ok, payload, mac} <- split(ticket),
         :ok <- compare_mac(hmac(secret, payload), mac),
         {:ok, claims} <- decode_payload(payload),
         :ok <- check_expiry(claims),
         :ok <- check_sha(claims, expected_sha) do
      {:ok, claims}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :invalid_ticket}
    end
  end

  def verify(_, _, _), do: {:error, :invalid_ticket}

  def encode_payload(claims) do
    Enum.join(
      [
        to_string(claims.jti),
        to_string(claims.request_id),
        String.downcase(to_string(claims.commit_sha)),
        to_string(claims.branch),
        to_string(claims.target_app),
        to_string(claims.exp)
      ],
      "\n"
    )
  end

  defp split(@prefix <> "." <> rest) do
    case String.split(rest, ".", parts: 2) do
      [payload_b64, mac_b64] ->
        with {:ok, payload} <- b64_decode(payload_b64),
             {:ok, mac} <- b64_decode(mac_b64) do
          {:ok, payload, mac}
        else
          _ -> {:error, :invalid_ticket}
        end

      _ ->
        {:error, :invalid_ticket}
    end
  end

  defp split(_), do: {:error, :invalid_ticket}

  defp decode_payload(payload) do
    case String.split(payload, "\n") do
      [jti, request_id, commit_sha, branch, target_app, exp] ->
        case Integer.parse(exp) do
          {exp_int, ""} ->
            {:ok,
             %{
               jti: jti,
               request_id: request_id,
               commit_sha: commit_sha,
               branch: branch,
               target_app: target_app,
               exp: exp_int
             }}

          _ ->
            {:error, :invalid_ticket}
        end

      _ ->
        {:error, :invalid_ticket}
    end
  end

  defp check_expiry(%{exp: exp}) do
    now = DateTime.utc_now() |> DateTime.to_unix()

    if exp > now do
      :ok
    else
      {:error, :expired}
    end
  end

  defp check_sha(_claims, nil), do: :ok
  defp check_sha(_claims, ""), do: :ok

  defp check_sha(%{commit_sha: sha}, expected) when is_binary(expected) do
    expected = expected |> String.trim() |> String.downcase()

    if byte_size(sha) == byte_size(expected) and Plug.Crypto.secure_compare(sha, expected) do
      :ok
    else
      {:error, :sha_mismatch}
    end
  end

  defp compare_mac(left, right) when is_binary(left) and is_binary(right) do
    if byte_size(left) == byte_size(right) and Plug.Crypto.secure_compare(left, right) do
      :ok
    else
      {:error, :bad_signature}
    end
  end

  defp hmac(secret, payload) do
    :crypto.mac(:hmac, :sha256, secret, payload)
  end

  defp b64(bin), do: Base.url_encode64(bin, padding: false)

  defp b64_decode(text) do
    Base.url_decode64(text, padding: false)
  end
end
