defmodule EAnyPanel.GuestApprovals do
  @moduledoc """
  Time-limited guest approval links. Recipients need no account. Only
  explicitly allowed, shareable blocks are visible. Password and vault
  blocks are never included.
  """

  import Ecto.Query
  alias EAnyPanel.{Accounts.GuestNames, Capabilities, Content, Hub, Nodeingen, Privacy, Repo}
  alias EAnyPanel.GuestApprovals.{Share, Signature}

  @providers [
    EAnyPanel.GuestApprovals.Providers.Pin,
    EAnyPanel.GuestApprovals.Providers.Wet,
    EAnyPanel.GuestApprovals.Providers.Scanned,
    EAnyPanel.GuestApprovals.Providers.ESign
  ]

  def providers, do: @providers

  def provider(id) when is_binary(id), do: Enum.find(@providers, &(&1.id() == id))

  def create_share(user_id, page_id, attrs \\ %{}) do
    attrs = stringify(attrs)

    with :ok <- Capabilities.require_enabled(user_id, "guest_approvals"),
         {:ok, page} <- fetch_page(user_id, page_id) do
      raw = "gst_" <> Base.url_encode64(:crypto.strong_rand_bytes(24), padding: false)
      ttl_hours = parse_int(attrs["ttl_hours"], 72) |> min(24 * 30) |> max(1)

      expires =
        DateTime.utc_now()
        |> DateTime.add(ttl_hours * 3600, :second)
        |> DateTime.truncate(:second)

      allowed = sanitize_block_ids(user_id, page.id, attrs["allowed_block_ids"] || [])
      tier = attrs["signature_tier"] || "pin"
      pin_hash = hash_pin(attrs["pin"])

      %Share{user_id: user_id, page_id: page.id}
      |> Share.changeset(%{
        token_hash: hash_token(raw),
        token_prefix: String.slice(raw, 0, 10),
        expires_at: expires,
        allowed_block_ids: allowed,
        include_body: truthy?(attrs["include_body"]),
        signature_tier: tier,
        pin_hash: pin_hash,
        status: "open",
        page_id: page.id
      })
      |> Repo.insert()
      |> case do
        {:ok, share} -> {:ok, share, raw}
        error -> error
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def fetch_public(token) when is_binary(token) do
    case Repo.get_by(Share, token_hash: hash_token(token)) do
      nil ->
        {:error, :not_found}

      share ->
        share = expire_if_needed(share)

        if share.status in ~w(open signed) and
             DateTime.compare(share.expires_at, DateTime.utc_now()) == :gt do
          {:ok, public_view(share)}
        else
          {:error, :expired}
        end
    end
  end

  def sign(token, attrs) when is_binary(token) do
    attrs = stringify(attrs)

    with {:ok, view} <- fetch_public(token),
         share <- Repo.get!(Share, view.id),
         :ok <- ensure_open(share),
         :ok <- verify_pin(share, attrs["pin"]),
         {:ok, provider} <- fetch_provider(attrs["method"] || share.signature_tier),
         {:ok, artifact} <- capture_artifact(provider.id(), attrs) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      signer =
        GuestNames.signer_name(
          attrs["signer_name"],
          token,
          attrs["locale"] || "tr"
        )

      payload = %{
        "share_id" => share.id,
        "page_id" => share.page_id,
        "method" => provider.id(),
        "legal_claim" => provider.legal_claim(),
        "signer_name" => signer,
        "artifact_hash" => artifact.hash,
        "allowed_block_ids" => share.allowed_block_ids
      }

      proof = Nodeingen.safe_sign("guest_signature", share.id, "signed", payload)
      payload_hash = (proof && proof.payload_hash) || Nodeingen.Canonical.hash(payload)

      {:ok, signature} =
        %Signature{}
        |> Signature.changeset(%{
          guest_share_id: share.id,
          signer_name: signer,
          method: provider.id(),
          legal_claim: provider.legal_claim(),
          payload_hash: payload_hash,
          artifact_hash: artifact.hash,
          artifact_svg: artifact.svg,
          cert_metadata: artifact.cert_metadata,
          proof_id: proof && proof.id,
          signed_at: now
        })
        |> Repo.insert()

      {:ok, _} =
        share
        |> Share.changeset(%{status: "signed"})
        |> Repo.update()

      {:ok, public_signature(signature, proof)}
    end
  end

  def canonical_document(token) do
    with {:ok, view} <- fetch_public(token) do
      doc = %{
        "share_id" => view.id,
        "title" => view.title,
        "blocks" => view.blocks,
        "body" => view.body
      }

      {:ok, %{canonical: Nodeingen.Canonical.encode(doc), hash: Nodeingen.Canonical.hash(doc)}}
    end
  end

  def list_for_page(user_id, page_id) do
    Repo.all(
      from s in Share,
        where: s.user_id == ^user_id and s.page_id == ^page_id,
        order_by: [desc: s.id],
        preload: [:signatures]
    )
  end

  defp public_view(share) do
    page = Repo.get!(EAnyPanel.HubEntry, share.page_id)
    blocks = visible_blocks(share)

    %{
      id: share.id,
      title: page.title,
      expires_at: share.expires_at,
      status: share.status,
      signature_tier: share.signature_tier,
      pin_required?: is_binary(share.pin_hash),
      include_body: share.include_body,
      body: if(share.include_body, do: masked_body(page.body), else: nil),
      blocks: blocks,
      signatures: list_signatures(share.id)
    }
  end

  defp visible_blocks(share) do
    allowed = MapSet.new(share.allowed_block_ids || [])

    Content.list_blocks(share.user_id, share.page_id)
    |> Enum.filter(fn block ->
      MapSet.member?(allowed, block.id) and shareable_block?(block)
    end)
    |> Enum.map(&public_block/1)
  end

  defp shareable_block?(block) do
    block.shareable != false and block.type not in ["password", "domain"] and
      not Privacy.never_shareable?(block)
  end

  defp public_block(block) do
    attrs = block.attrs || %{}

    %{
      id: block.id,
      type: block.type,
      text: Map.get(attrs, "text") || Map.get(attrs, "title") || Map.get(attrs, "url") || ""
    }
  end

  defp masked_body(nil), do: ""

  defp masked_body(body) when is_binary(body) do
    body
    |> String.replace(~r/(?i)(password|şifre|parola|secret)\s*[:=]\s*\S+/u, "\\1: ••••••")
  end

  defp sanitize_block_ids(user_id, page_id, ids) do
    wanted =
      ids
      |> List.wrap()
      |> Enum.map(&parse_int(&1, 0))
      |> Enum.filter(&(&1 > 0))
      |> MapSet.new()

    Content.list_blocks(user_id, page_id)
    |> Enum.filter(fn block -> MapSet.member?(wanted, block.id) and shareable_block?(block) end)
    |> Enum.map(& &1.id)
  end

  defp capture_artifact("pin", _attrs), do: {:ok, %{hash: nil, svg: nil, cert_metadata: %{}}}

  defp capture_artifact("wet", attrs) do
    svg = attrs["signature_svg"] || attrs["svg"] || ""
    png = attrs["signature_png"] || attrs["png"] || ""
    blob = if svg != "", do: svg, else: png

    if String.trim(blob) == "" do
      {:error, :missing_signature}
    else
      {:ok,
       %{
         hash: Nodeingen.Canonical.hash_bytes(blob),
         svg: String.slice(svg, 0, 200_000),
         cert_metadata: %{}
       }}
    end
  end

  defp capture_artifact(method, attrs) when method in ["scanned", "esign"] do
    bytes = decode_upload(attrs["file_base64"] || attrs["document"])

    if bytes == "" do
      {:error, :missing_document}
    else
      hash = Nodeingen.Canonical.hash_bytes(bytes)

      meta =
        if method == "esign" do
          extract_esign_metadata(bytes, attrs["filename"])
        else
          %{"kind" => "scanned_wet_document"}
        end

      {:ok, %{hash: hash, svg: nil, cert_metadata: meta}}
    end
  end

  defp capture_artifact(_, _), do: {:error, :unknown_method}

  defp extract_esign_metadata(bytes, filename) do
    %{
      "kind" => "external_esignature",
      "filename" => filename || "",
      "sha256" => Nodeingen.Canonical.hash_bytes(bytes),
      "qualified_5070" => false,
      "note" =>
        "Yüklenen .p7s / imzalı PDF kaydı. Nitelikli 5070 iddiası yoktur; QTSP bağlanınca doğrulanır.",
      "certificates" => pem_subjects(bytes)
    }
  end

  defp pem_subjects(bytes) do
    Regex.scan(~r/-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----/s, bytes)
    |> Enum.map(fn [pem] ->
      try do
        [entry] = :public_key.pem_decode(pem)
        cert = :public_key.pem_entry_decode(entry)
        %{subject: inspect(elem(cert, 1))}
      rescue
        _ -> %{subject: "unparsed"}
      end
    end)
  end

  defp decode_upload(nil), do: ""
  defp decode_upload(""), do: ""

  defp decode_upload(value) when is_binary(value) do
    trimmed = value |> String.replace(~r/^data:[^;]+;base64,/, "") |> String.trim()

    case Base.decode64(trimmed) do
      {:ok, bin} -> bin
      :error -> value
    end
  end

  defp list_signatures(share_id) do
    Repo.all(from s in Signature, where: s.guest_share_id == ^share_id, order_by: [asc: s.id])
    |> Enum.map(&public_signature(&1, nil))
  end

  defp public_signature(signature, proof) do
    %{
      id: signature.id,
      signer_name: signature.signer_name,
      method: signature.method,
      legal_claim: signature.legal_claim,
      payload_hash: signature.payload_hash,
      artifact_hash: signature.artifact_hash,
      signed_at: signature.signed_at,
      proof: proof
    }
  end

  defp expire_if_needed(share) do
    if share.status == "open" and DateTime.compare(share.expires_at, DateTime.utc_now()) != :gt do
      {:ok, updated} = share |> Share.changeset(%{status: "expired"}) |> Repo.update()
      updated
    else
      share
    end
  end

  defp ensure_open(%Share{status: "open"}), do: :ok
  defp ensure_open(_), do: {:error, :already_signed}

  defp verify_pin(%Share{pin_hash: nil}, _), do: :ok

  defp verify_pin(%Share{pin_hash: hash}, pin) when is_binary(pin) do
    if Plug.Crypto.secure_compare(hash, hash_pin(pin) || ""), do: :ok, else: {:error, :bad_pin}
  end

  defp verify_pin(_, _), do: {:error, :bad_pin}

  defp fetch_provider(id) do
    case provider(id) do
      nil -> {:error, :unknown_method}
      mod -> {:ok, mod}
    end
  end

  defp hash_token(raw), do: :crypto.hash(:sha256, raw) |> Base.encode16(case: :lower)

  defp hash_pin(nil), do: nil
  defp hash_pin(""), do: nil

  defp hash_pin(pin) when is_binary(pin) do
    :crypto.hash(:sha256, "guest-pin:" <> pin) |> Base.encode16(case: :lower)
  end

  defp parse_int(n, _default) when is_integer(n), do: n

  defp parse_int(s, default) when is_binary(s) do
    case Integer.parse(s) do
      {n, _} -> n
      _ -> default
    end
  end

  defp parse_int(_, default), do: default

  defp truthy?(v), do: v in [true, "true", "1", 1, "on"]

  defp stringify(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp fetch_page(user_id, page_id) do
    {:ok, Hub.get!(user_id, page_id)}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end
end
