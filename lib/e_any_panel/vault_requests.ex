defmodule EAnyPanel.VaultRequests do
  @moduledoc """
  NOTINGEN secure vault request / approval flow.

  AI agents never receive secrets in MCP tool responses. After human approval:
  - `brokered`: short-lived grant for server-side proxy use
  - `sealed`: ciphertext for the agent's runtime public key (single-use)
  - `plain`: only non-secret items (bookmarks/notes the owner allows)

  Secrets are never written to logs, audit details, memory, embeddings, or errors.
  """

  import Ecto.Query
  require Logger

  alias EAnyPanel.{Audit, Panel, PersonalPasswords, Repo}
  alias EAnyPanel.VaultRequests.{ApprovalPin, Request}

  @rate_window_sec 600
  @rate_max 20

  def create(user_id, attrs, meta \\ %{}) do
    attrs = stringify(attrs)
    meta = stringify(meta)

    with :ok <- rate_limit(user_id, meta),
         {:ok, cast} <- cast_request(attrs, meta) do
      now = utc_now()
      ttl = cast["ttl_seconds"] || 300
      expires = DateTime.add(now, ttl, :second)

      %Request{user_id: user_id}
      |> Request.changeset(
        Map.merge(cast, %{
          "status" => "pending",
          "expires_at" => expires,
          "action" => cast["scope"] || "use"
        })
      )
      |> Repo.insert()
      |> case do
        {:ok, req} ->
          Audit.log(
            user_id,
            "vault_request_created",
            "vault_request",
            req.id,
            meta,
            safe_audit(req)
          )

          notify_owner(user_id, req)
          {:ok, public(req)}

        error ->
          error
      end
    end
  end

  def get(user_id, id) do
    case Repo.get_by(Request, id: parse_id(id), user_id: user_id) do
      nil -> {:error, :not_found}
      req -> {:ok, expire_if_needed(req)}
    end
  end

  def list_pending(user_id) do
    expire_stale(user_id)

    Repo.all(
      from r in Request,
        where: r.user_id == ^user_id and r.status == "pending",
        order_by: [desc: r.inserted_at]
    )
    |> Enum.map(&public/1)
  end

  def list_recent(user_id, limit \\ 40) do
    expire_stale(user_id)

    Repo.all(
      from r in Request,
        where: r.user_id == ^user_id,
        order_by: [desc: r.inserted_at],
        limit: ^limit
    )
    |> Enum.map(&public/1)
  end

  @doc """
  Approve after PIN re-auth. Modes: `:once` or `{:minutes, n}`.
  Never returns the plaintext secret to the caller of this function's public map
  except sealed ciphertext (not usable as model text) or brokered grant id.
  """
  def approve(user_id, id, pin, mode, opts \\ %{}) do
    opts = stringify(opts)

    with {:ok, req} <- get(user_id, id),
         :ok <- ensure_pending(req),
         :ok <- ApprovalPin.verify(user_id, pin),
         :ok <- ensure_not_device_blocked(req, opts) do
      now = utc_now()

      grant_until =
        case mode do
          :once -> DateTime.add(now, req.ttl_seconds || 300, :second)
          {:minutes, n} when is_integer(n) and n > 0 -> DateTime.add(now, n * 60, :second)
          _ -> DateTime.add(now, req.ttl_seconds || 300, :second)
        end

      delivery = resolve_delivery(req)

      case materialize_delivery(user_id, req, delivery, grant_until) do
        {:ok, updates, public_extra} ->
          {:ok, updated} =
            req
            |> Request.changeset(
              Map.merge(updates, %{
                "status" => "approved",
                "approved_at" => now,
                "grant_until" => grant_until,
                "delivery_mode" => delivery
              })
            )
            |> Repo.update()

          Audit.log(
            user_id,
            "vault_request_approved",
            "vault_request",
            updated.id,
            opts,
            safe_audit(updated)
          )

          {:ok, Map.merge(public(updated), public_extra)}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  def deny(user_id, id, pin, meta \\ %{}) do
    with {:ok, req} <- get(user_id, id),
         :ok <- ensure_pending(req),
         :ok <- ApprovalPin.verify(user_id, pin) do
      now = utc_now()

      {:ok, updated} =
        req
        |> Request.changeset(%{"status" => "denied", "denied_at" => now})
        |> Repo.update()

      Audit.log(
        user_id,
        "vault_request_denied",
        "vault_request",
        updated.id,
        meta,
        safe_audit(updated)
      )

      {:ok, public(updated)}
    end
  end

  def revoke(user_id, id, meta \\ %{}) do
    with {:ok, req} <- get(user_id, id) do
      if req.status in ["approved", "pending"] do
        now = utc_now()

        {:ok, updated} =
          req
          |> Request.changeset(%{
            "status" => "revoked",
            "revoked_at" => now,
            "grant_token_hash" => nil,
            "sealed_blob" => nil
          })
          |> Repo.update()

        Audit.log(
          user_id,
          "vault_request_revoked",
          "vault_request",
          updated.id,
          meta,
          safe_audit(updated)
        )

        {:ok, public(updated)}
      else
        {:ok, public(req)}
      end
    end
  end

  @doc """
  Brokered HTTP call: injects secret into Authorization header server-side.
  Returns only status/body of the upstream call — never the secret.
  """
  def broker_http(user_id, grant_token, %{url: url} = opts) when is_binary(url) do
    with {:ok, req} <- fetch_by_grant(user_id, grant_token),
         :ok <- ensure_grant_active(req),
         {:ok, secret} <- load_secret_for(user_id, req),
         {:ok, response} <- do_broker_http(url, secret, opts) do
      mark_used(req)

      Audit.log(user_id, "vault_broker_used", "vault_request", req.id, %{}, %{
        target: redact_url(url),
        status: response.status
      })

      {:ok, %{status: response.status, body: truncate_body(response.body), headers: []}}
    end
  end

  def public(%Request{} = r) do
    %{
      id: r.id,
      status: r.status,
      title: r.title,
      purpose: r.purpose,
      scope: r.scope,
      target: r.target,
      item_kind: r.item_kind,
      item_query: r.item_query,
      item_id: r.item_id,
      ttl_seconds: r.ttl_seconds,
      delivery_mode: r.delivery_mode,
      agent_name: r.agent_name,
      requested_by: r.requested_by,
      device_only: r.device_only,
      flagged_external: r.flagged_external,
      flag_reason: r.flag_reason,
      grant_until: r.grant_until,
      expires_at: r.expires_at,
      approved_at: r.approved_at,
      denied_at: r.denied_at,
      revoked_at: r.revoked_at,
      used_at: r.used_at,
      delivery_note: r.delivery_note,
      inserted_at: r.inserted_at,
      # Never include password, sealed plaintext, grant raw token, or username/secret fields.
      has_grant?: not is_nil(r.grant_token_hash) and r.status == "approved",
      has_sealed?: not is_nil(r.sealed_blob) and r.status == "approved"
    }
  end

  # —— internals ——

  defp cast_request(attrs, meta) do
    scope = normalize_scope(attrs["scope"] || attrs["action"] || "use")
    item_kind = attrs["item_kind"] || guess_kind(attrs)

    query =
      String.trim(attrs["item"] || attrs["query"] || attrs["title"] || attrs["item_query"] || "")

    purpose = String.trim(attrs["purpose"] || attrs["reason"] || "")
    target = String.trim(attrs["target"] || "")
    ttl = parse_ttl(attrs["ttl"] || attrs["ttl_seconds"])
    delivery = preferred_delivery(item_kind, scope, attrs["delivery_mode"])
    flagged? = truthy?(attrs["from_external_content"]) or truthy?(meta["from_external_content"])
    device_only? = truthy?(attrs["device_only"]) or item_kind == "device_secret"

    if query == "" and blank?(attrs["item_id"]) do
      {:error, :missing_item}
    else
      title =
        String.slice(
          attrs["title"] || "#{item_kind}: #{(query != "" && query) || attrs["item_id"]}",
          0,
          200
        )

      {:ok,
       %{
         "title" => title,
         "purpose" => purpose,
         "reason" => purpose,
         "scope" => scope,
         "target" => target,
         "item_kind" => item_kind,
         "item_query" => query,
         "item_id" => attrs["item_id"] && to_string(attrs["item_id"]),
         "ttl_seconds" => ttl,
         "delivery_mode" => delivery,
         "agent_public_key" => attrs["agent_public_key"] || attrs["public_key"],
         "device_only" => device_only?,
         "flagged_external" => flagged?,
         "flag_reason" => if(flagged?, do: "external_content", else: ""),
         "agent_name" => meta["agent_name"] || meta["tool"] || attrs["agent_name"] || "mcp-agent",
         "agent_token_prefix" => meta["token_prefix"] || "",
         "requested_by" => meta["tool"] || "mcp"
       }}
    end
  end

  defp preferred_delivery("password", "use", _), do: "brokered"
  defp preferred_delivery("password", "reveal", "sealed"), do: "sealed"
  defp preferred_delivery("password", "reveal", _), do: "sealed"
  defp preferred_delivery("device_secret", _, _), do: "sealed"
  defp preferred_delivery(_, _, "plain"), do: "plain"
  defp preferred_delivery(kind, _, _) when kind in ~w(bookmark note link), do: "plain"
  defp preferred_delivery(_, _, mode) when mode in ~w(brokered sealed plain), do: mode
  defp preferred_delivery(_, _, _), do: "brokered"

  defp resolve_delivery(%Request{item_kind: kind, scope: scope, delivery_mode: mode}) do
    preferred_delivery(kind, scope, mode)
  end

  defp materialize_delivery(user_id, req, "brokered", grant_until) do
    with {:ok, _secret} <- load_secret_for(user_id, req) do
      raw = "ngrnt_" <> Base.url_encode64(:crypto.strong_rand_bytes(24), padding: false)
      hash = hash_token(raw)

      {:ok,
       %{
         "grant_token_hash" => hash,
         "delivery_note" => "Brokered grant — secret never returned to AI",
         "sealed_blob" => nil
       }, %{grant_token: raw, grant_until: grant_until, delivery: "brokered"}}
    end
  end

  defp materialize_delivery(user_id, req, "sealed", grant_until) do
    with {:ok, secret} <- load_secret_for(user_id, req),
         {:ok, blob} <- seal(secret, req.agent_public_key) do
      {:ok,
       %{
         "sealed_blob" => blob,
         "grant_token_hash" => nil,
         "delivery_note" => "Sealed single-use ciphertext — not for model context"
       },
       %{
         sealed: Base.encode64(blob),
         grant_until: grant_until,
         delivery: "sealed",
         single_use: true
       }}
    end
  end

  defp materialize_delivery(user_id, req, "plain", _grant_until) do
    if req.item_kind in ~w(bookmark note link) do
      case load_non_secret(user_id, req) do
        {:ok, payload} ->
          {:ok, %{"delivery_note" => "Non-secret item after approval", "sealed_blob" => nil},
           %{item: payload, delivery: "plain"}}

        error ->
          error
      end
    else
      {:error, :plain_not_allowed_for_secrets}
    end
  end

  defp load_secret_for(user_id, %Request{item_kind: "password"} = req) do
    passwords = PersonalPasswords.list(user_id)

    found =
      cond do
        req.item_id ->
          PersonalPasswords.get(user_id, req.item_id)

        req.item_query != "" ->
          q = String.downcase(req.item_query)

          Enum.find(passwords, fn p ->
            String.contains?(String.downcase(p.title || ""), q)
          end)

        true ->
          nil
      end

    case found do
      nil ->
        {:error, :item_not_found}

      %{password: pw} when is_binary(pw) and pw != "" ->
        # Cloak already decrypts on load; keep in process only.
        {:ok, pw}

      _ ->
        {:error, :item_not_found}
    end
  end

  defp load_secret_for(_user_id, %Request{item_kind: "device_secret"}) do
    {:error, :device_only_requires_device_approval}
  end

  defp load_secret_for(user_id, req), do: load_non_secret(user_id, req)

  defp load_non_secret(_user_id, %Request{item_kind: kind} = req)
       when kind in ~w(bookmark link) do
    bookmarks = Panel.list_bookmarks()
    q = String.downcase(req.item_query || "")

    found =
      Enum.find(bookmarks, fn b ->
        (req.item_id && to_string(b.id) == to_string(req.item_id)) ||
          (q != "" &&
             (String.contains?(String.downcase(b.title || ""), q) ||
                String.contains?(String.downcase(b.url || ""), q)))
      end)

    if found,
      do: {:ok, %{id: found.id, title: found.title, url: found.url}},
      else: {:error, :item_not_found}
  end

  defp load_non_secret(user_id, %Request{item_kind: "note"} = req) do
    case EAnyPanel.Cards.search(user_id, req.item_query || "") do
      [card | _] -> {:ok, %{id: card.id, title: card.title, body: card.body}}
      _ -> {:error, :item_not_found}
    end
  end

  defp load_non_secret(_, _), do: {:error, :item_not_found}

  defp seal(_secret, key) when key in [nil, ""], do: {:error, :missing_agent_public_key}

  defp seal(secret, public_key_b64) when is_binary(public_key_b64) do
    # Simple sealed box: AES-256-GCM with key derived from provided material.
    # Agents should pass a base64 32-byte key for their runtime secret store.
    case Base.decode64(public_key_b64) do
      {:ok, key} when byte_size(key) == 32 ->
        iv = :crypto.strong_rand_bytes(12)

        {ct, tag} =
          :crypto.crypto_one_time_aead(:aes_256_gcm, key, iv, secret, "notingen-vault", true)

        {:ok, iv <> tag <> ct}

      {:ok, _} ->
        {:error, :invalid_agent_public_key}

      :error ->
        {:error, :invalid_agent_public_key}
    end
  end

  defp do_broker_http(url, secret, opts) do
    header_name = opts[:header] || opts["header"] || "authorization"
    scheme = opts[:scheme] || opts["scheme"] || "Bearer"
    headers = [{header_name, "#{scheme} #{secret}"}]

    case Req.request(
           method: opts[:method] || :get,
           url: url,
           headers: headers,
           receive_timeout: 15_000
         ) do
      {:ok, %{status: status, body: body}} ->
        {:ok, %{status: status, body: body}}

      {:error, _} ->
        {:error, :broker_upstream_failed}
    end
  end

  defp fetch_by_grant(user_id, raw) do
    hash = hash_token(raw)

    case Repo.get_by(Request, user_id: user_id, grant_token_hash: hash) do
      nil -> {:error, :invalid_grant}
      req -> {:ok, expire_if_needed(req)}
    end
  end

  defp ensure_grant_active(%Request{status: "approved", grant_until: until, used_at: nil} = req) do
    if until && DateTime.compare(utc_now(), until) == :gt do
      expire_req(req)
      {:error, :grant_expired}
    else
      :ok
    end
  end

  defp ensure_grant_active(%Request{used_at: used}) when not is_nil(used),
    do: {:error, :grant_used}

  defp ensure_grant_active(_), do: {:error, :grant_inactive}

  defp mark_used(req) do
    req
    |> Request.changeset(%{"used_at" => utc_now(), "status" => "used", "grant_token_hash" => nil})
    |> Repo.update()
  end

  defp ensure_pending(%Request{status: "pending"}), do: :ok
  defp ensure_pending(%Request{status: status}), do: {:error, {:not_pending, status}}

  defp ensure_not_device_blocked(%Request{device_only: true}, %{"device_confirmed" => true}),
    do: :ok

  defp ensure_not_device_blocked(%Request{device_only: true}, _),
    do: {:error, :device_only_requires_device_approval}

  defp ensure_not_device_blocked(_, _), do: :ok

  defp rate_limit(user_id, meta) do
    since = DateTime.add(utc_now(), -@rate_window_sec, :second)
    prefix = meta["token_prefix"] || ""

    count =
      Repo.aggregate(
        from(r in Request,
          where:
            r.user_id == ^user_id and r.inserted_at >= ^since and
              (r.agent_token_prefix == ^prefix or ^prefix == "")
        ),
        :count
      )

    if count >= @rate_max, do: {:error, :rate_limited}, else: :ok
  end

  defp expire_stale(user_id) do
    now = utc_now()

    from(r in Request,
      where: r.user_id == ^user_id and r.status == "pending" and r.expires_at < ^now
    )
    |> Repo.update_all(set: [status: "expired", updated_at: now])

    from(r in Request,
      where:
        r.user_id == ^user_id and r.status == "approved" and not is_nil(r.grant_until) and
          r.grant_until < ^now
    )
    |> Repo.update_all(set: [status: "expired", grant_token_hash: nil, updated_at: now])
  end

  defp expire_if_needed(%Request{} = req) do
    now = utc_now()

    cond do
      (req.status == "pending" and req.expires_at) && DateTime.compare(now, req.expires_at) == :gt ->
        expire_req(req)

      (req.status == "approved" and req.grant_until) &&
          DateTime.compare(now, req.grant_until) == :gt ->
        expire_req(req)

      true ->
        req
    end
  end

  defp expire_req(req) do
    {:ok, updated} =
      req
      |> Request.changeset(%{
        "status" => "expired",
        "grant_token_hash" => nil,
        "sealed_blob" => nil
      })
      |> Repo.update()

    updated
  end

  defp notify_owner(user_id, req) do
    # In-app inbox is source of truth; web-push fanout is best-effort.
    Phoenix.PubSub.broadcast(
      EAnyPanel.PubSub,
      "notingen:approvals:#{user_id}",
      {:vault_request_pending, public(req)}
    )

    :ok
  rescue
    _ -> :ok
  end

  defp safe_audit(req) do
    %{
      scope: req.scope,
      item_kind: req.item_kind,
      delivery_mode: req.delivery_mode,
      agent_name: req.agent_name,
      flagged_external: req.flagged_external,
      target: redact_url(req.target)
    }
  end

  defp redact_url(nil), do: ""

  defp redact_url(url) when is_binary(url) do
    String.replace(url, ~r/([?&](token|key|password|secret)=)[^&]*/i, "\\1REDACTED")
  end

  defp truncate_body(body) when is_binary(body), do: String.slice(body, 0, 2000)
  defp truncate_body(body), do: inspect(body) |> String.slice(0, 2000)

  defp hash_token(raw), do: :crypto.hash(:sha256, raw) |> Base.encode16(case: :lower)
  defp utc_now, do: DateTime.utc_now() |> DateTime.truncate(:second)
  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {i, ""} -> i
      _ -> -1
    end
  end

  defp parse_ttl(nil), do: 300
  defp parse_ttl(n) when is_integer(n), do: min(max(n, 30), 86_400)

  defp parse_ttl(s) when is_binary(s) do
    case Integer.parse(s) do
      {n, _} -> parse_ttl(n)
      _ -> 300
    end
  end

  defp normalize_scope("reveal"), do: "reveal"
  defp normalize_scope("use"), do: "use"
  defp normalize_scope("store"), do: "use"
  defp normalize_scope("copy"), do: "reveal"
  defp normalize_scope(_), do: "use"

  defp guess_kind(%{"url" => _}), do: "bookmark"
  defp guess_kind(%{"item_kind" => k}) when is_binary(k), do: k
  defp guess_kind(_), do: "password"

  defp truthy?(v) when v in [true, "true", "1", 1, "yes"], do: true
  defp truthy?(_), do: false
  defp blank?(nil), do: true
  defp blank?(""), do: true
  defp blank?(_), do: false

  defp stringify(map) when is_map(map), do: Map.new(map, fn {k, v} -> {to_string(k), v} end)
  defp stringify(_), do: %{}
end
