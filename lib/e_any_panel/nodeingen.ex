defmodule EAnyPanel.Nodeingen do
  @moduledoc """
  Local Ed25519 node identity and cryptographic proofs.

  Signing is immediate and local. Merkle batching and optional public anchors
  run later in a background tick and send hashes only.
  """

  import Ecto.Query
  require Logger

  alias EAnyPanel.Repo
  alias EAnyPanel.Nodeingen.{Canonical, Identity, Merkle, MerkleBatch, Proof}

  def ensure_identity! do
    case Repo.one(from i in Identity, order_by: [asc: i.id], limit: 1) do
      %Identity{} = identity -> identity
      nil -> create_identity!()
    end
  end

  def public_identity do
    identity = ensure_identity!()

    %{
      did: identity.did,
      public_key: identity.public_key,
      algorithm: "ed25519",
      anchor_adapter: identity.anchor_adapter,
      anchor_config: public_anchor_config(identity.anchor_config)
    }
  end

  def set_anchor_adapter(adapter, config \\ %{}) when is_binary(adapter) do
    identity = ensure_identity!()
    config = stringify(config) |> Map.take(["rpc_url", "calendar_url"])

    identity
    |> Identity.changeset(%{anchor_adapter: adapter, anchor_config: config})
    |> Repo.update()
  end

  def sign_event(subject_type, subject_id, decision, payload)
      when is_binary(subject_type) and is_map(payload) do
    identity = ensure_identity!()
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    canonical =
      payload
      |> stringify()
      |> Map.merge(%{
        "subject_type" => subject_type,
        "subject_id" => to_string(subject_id),
        "decision" => to_string(decision || ""),
        "signed_at" => DateTime.to_iso8601(now),
        "did" => identity.did
      })

    hash = Canonical.hash(canonical)
    signature = sign_hash(identity, hash)

    %Proof{}
    |> Proof.changeset(%{
      subject_type: subject_type,
      subject_id: to_string(subject_id),
      decision: to_string(decision || ""),
      payload_hash: hash,
      signature: signature,
      public_key: identity.public_key,
      algorithm: "ed25519",
      signed_at: now
    })
    |> Repo.insert()
    |> case do
      {:ok, proof} -> {:ok, public_proof(proof)}
      error -> error
    end
  rescue
    error ->
      Logger.warning("nodeingen sign skipped: #{Exception.message(error)}")
      {:error, :sign_failed}
  end

  def safe_sign(subject_type, subject_id, decision, payload) do
    case sign_event(subject_type, subject_id, decision, payload) do
      {:ok, proof} -> proof
      _ -> nil
    end
  end

  def verify(%{payload_hash: hash, signature: signature, public_key: public_key}) do
    verify(hash, signature, public_key)
  end

  def verify(hash, signature, public_key)
      when is_binary(hash) and is_binary(signature) and is_binary(public_key) do
    with {:ok, sig} <- decode64(signature),
         {:ok, pub} <- decode64(public_key) do
      if :crypto.verify(:eddsa, :none, hash, sig, [pub, :ed25519]) do
        {:ok, :valid}
      else
        {:error, :invalid}
      end
    else
      _ -> {:error, :invalid}
    end
  rescue
    _ -> {:error, :invalid}
  end

  def verify(_, _, _), do: {:error, :invalid}

  def get_proof_by_hash(hash) when is_binary(hash) do
    case Repo.get_by(Proof, payload_hash: hash) do
      nil -> {:error, :not_found}
      proof -> {:ok, public_proof(proof)}
    end
  end

  def list_recent_proofs(limit \\ 20) do
    Repo.all(from p in Proof, order_by: [desc: p.id], limit: ^limit)
    |> Enum.map(&public_proof/1)
  end

  def hmac_sign(payload) when is_binary(payload) do
    identity = ensure_identity!()
    secret = identity.hmac_secret
    :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)
  end

  def hmac_verify(payload, mac) when is_binary(payload) and is_binary(mac) do
    expected = hmac_sign(payload)
    Plug.Crypto.secure_compare(expected, String.downcase(mac))
  end

  def batch_pending(limit \\ 64) do
    proofs =
      Repo.all(
        from p in Proof,
          where: is_nil(p.merkle_batch_id),
          order_by: [asc: p.id],
          limit: ^limit
      )

    if proofs == [] do
      {:ok, :empty}
    else
      identity = ensure_identity!()
      hashes = Enum.map(proofs, & &1.payload_hash)
      root = Merkle.root(hashes)

      {:ok, batch} =
        %MerkleBatch{}
        |> MerkleBatch.changeset(%{
          root_hash: root,
          adapter: identity.anchor_adapter || "none",
          status: "pending",
          leaf_count: length(proofs)
        })
        |> Repo.insert()

      ids = Enum.map(proofs, & &1.id)

      from(p in Proof, where: p.id in ^ids)
      |> Repo.update_all(set: [merkle_batch_id: batch.id])

      anchor_batch(batch, identity)
    end
  end

  def public_proof(%Proof{} = proof) do
    %{
      id: proof.id,
      subject_type: proof.subject_type,
      subject_id: proof.subject_id,
      decision: proof.decision,
      payload_hash: proof.payload_hash,
      signature: proof.signature,
      public_key: proof.public_key,
      algorithm: proof.algorithm,
      signed_at: proof.signed_at,
      merkle_batch_id: proof.merkle_batch_id
    }
  end

  defp create_identity! do
    {pub, priv} = :crypto.generate_key(:eddsa, :ed25519)
    pub_b64 = Base.encode64(pub)
    priv_b64 = Base.encode64(priv)
    hmac = Base.encode64(:crypto.strong_rand_bytes(32))
    did = "did:notingen:" <> Base.url_encode64(pub, padding: false)

    %Identity{}
    |> Identity.changeset(%{
      did: did,
      public_key: pub_b64,
      private_key: priv_b64,
      hmac_secret: hmac,
      anchor_adapter: "none",
      anchor_config: %{}
    })
    |> Repo.insert!()
  end

  defp sign_hash(identity, hash) do
    {:ok, priv} = decode64(identity.private_key)
    :crypto.sign(:eddsa, :none, hash, [priv, :ed25519]) |> Base.encode64()
  end

  defp anchor_batch(batch, identity) do
    adapter = EAnyPanel.Nodeingen.Anchor.adapter(identity.anchor_adapter)
    opts = identity.anchor_config || %{}

    case adapter.anchor(batch.root_hash, opts) do
      {:ok, receipt} ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        status = if identity.anchor_adapter == "none", do: "local", else: "anchored"

        batch
        |> MerkleBatch.changeset(%{status: status, receipt: receipt, anchored_at: now})
        |> Repo.update()

      {:error, reason} ->
        Logger.warning("nodeingen anchor failed: #{inspect(reason)}")

        batch
        |> MerkleBatch.changeset(%{
          status: "failed",
          receipt: %{"error" => inspect(reason), "root_hash" => batch.root_hash}
        })
        |> Repo.update()
    end
  end

  defp public_anchor_config(config) when is_map(config) do
    Map.take(stringify(config), ["rpc_url", "calendar_url"])
  end

  defp public_anchor_config(_), do: %{}

  defp decode64(value) when is_binary(value) do
    case Base.decode64(value) do
      {:ok, bin} -> {:ok, bin}
      :error -> Base.decode64(value, padding: false)
    end
  end

  defp stringify(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end
end
