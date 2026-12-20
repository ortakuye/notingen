defmodule EAnyPanel.ErpWebhooks do
  @moduledoc """
  Universal ERP / CRM / bank approval intake. Creates a PR #53 N-of-M
  vault_request card. Callbacks are signed and delivered asynchronously.
  """

  import Ecto.Query
  require Logger

  alias EAnyPanel.{Capabilities, HttpGuard, Nodeingen, Repo, VaultRequests}
  alias EAnyPanel.ErpWebhooks.{Delivery, Envelope, Sap}

  @max_attempts 6

  def create(user_id, attrs) do
    attrs = stringify(attrs)

    with :ok <- Capabilities.require_enabled(user_id, "erp_webhooks"),
         {:ok, key} <- require_idempotency(attrs),
         {:ok, existing} <- find_existing(user_id, key) do
      case existing do
        %Envelope{} = env -> {:ok, public(env), :duplicate}
        nil -> insert_new(user_id, attrs, key)
      end
    end
  end

  def get(user_id, id) do
    id = parse_id(id)

    case Repo.get_by(Envelope, id: id, user_id: user_id) do
      nil -> {:error, :not_found}
      env -> {:ok, public(refresh_status(env))}
    end
  end

  def on_request_resolved(req) when is_map(req) do
    case Repo.get_by(Envelope, vault_request_id: req.id) do
      nil ->
        :ok

      env ->
        status =
          case req.status do
            "approved" -> "approved"
            "denied" -> "denied"
            "expired" -> "expired"
            _ -> env.status
          end

        if status != env.status do
          {:ok, env} = env |> Envelope.changeset(%{status: status}) |> Repo.update()
          enqueue_callback(env, status)
        end

        :ok
    end
  rescue
    error ->
      Logger.warning("erp webhook resolve hook failed: #{Exception.message(error)}")
      :ok
  end

  def deliver_pending(limit \\ 20) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    deliveries =
      Repo.all(
        from d in Delivery,
          where:
            d.status == "pending" and (is_nil(d.next_attempt_at) or d.next_attempt_at <= ^now),
          order_by: [asc: d.id],
          limit: ^limit,
          preload: [:envelope]
      )

    Enum.each(deliveries, &deliver_one/1)
    length(deliveries)
  end

  def public(%Envelope{} = env) do
    req =
      if env.vault_request_id do
        case VaultRequests.get(env.user_id, env.vault_request_id) do
          {:ok, r} -> VaultRequests.public(r)
          _ -> nil
        end
      end

    proof =
      Nodeingen.list_recent_proofs(50)
      |> Enum.find(&(&1.subject_type == "erp_approval" and &1.subject_id == to_string(env.id)))

    %{
      id: env.id,
      source: env.source,
      external_ref: env.external_ref,
      idempotency_key: env.idempotency_key,
      title: env.title,
      summary: env.summary,
      amount: env.amount,
      currency: env.currency,
      status: env.status,
      vault_request_id: env.vault_request_id,
      required_approvals: req && req.required_approvals,
      approved_count: req && req.approved_count,
      conversation_id: req && req.conversation_id,
      sap: sap_fields(env),
      proof:
        proof && Map.take(proof, [:payload_hash, :signature, :public_key, :algorithm, :signed_at])
    }
  end

  def enrich_public(%{id: id} = card) when is_integer(id) do
    case Repo.get_by(Envelope, vault_request_id: id) do
      nil ->
        card

      env ->
        sap = sap_fields(env)

        card
        |> Map.put(:erp_source, env.source)
        |> Map.put(:amount, env.amount)
        |> Map.put(:currency, env.currency)
        |> Map.put(:sap, sap)
    end
  end

  def enrich_public(card), do: card

  def sap_fields(%Envelope{} = env) do
    meta = stringify(env.metadata || %{})
    Sap.extract(meta["sap"] || meta)
  end

  defp insert_new(user_id, attrs, key) do
    sap = Sap.extract(attrs)
    source = normalize_source(attrs["source"], sap)
    title = Sap.default_title(sap, attrs["title"] || "")
    callback = blank_to_nil(attrs["callback_url"])
    external_ref = Sap.default_ref(sap, attrs["external_ref"])
    metadata = merge_sap_metadata(attrs["metadata"], sap)

    with :ok <- validate_title(title),
         :ok <- validate_callback(callback),
         {:ok, req} <- create_vault_request(user_id, attrs, source, title, external_ref) do
      {:ok, env} =
        %Envelope{user_id: user_id}
        |> Envelope.changeset(%{
          vault_request_id: req.id,
          source: source,
          external_ref: external_ref,
          idempotency_key: key,
          title: title,
          summary: to_string(attrs["summary"] || ""),
          amount: attrs["amount"] && to_string(attrs["amount"]),
          currency: attrs["currency"] && to_string(attrs["currency"]),
          callback_url: callback,
          metadata: metadata,
          status: "pending"
        })
        |> Repo.insert()

      _ =
        Nodeingen.safe_sign("erp_approval", env.id, "created", %{
          "envelope_id" => env.id,
          "vault_request_id" => req.id,
          "source" => source,
          "external_ref" => env.external_ref,
          "idempotency_key" => key,
          "required_approvals" => req.required_approvals
        })

      {:ok, public(env), :created}
    end
  end

  defp create_vault_request(user_id, attrs, source, title, external_ref) do
    source_system =
      case source do
        "crm" -> "crm"
        "bank" -> "bank"
        _ -> "erp"
      end

    VaultRequests.create(
      user_id,
      %{
        "item_kind" => "approval",
        "title" => title,
        "purpose" => attrs["summary"] || title,
        "scope" => "approve",
        "delivery_mode" => "none",
        "source_system" => source_system,
        "source_ref" => external_ref || attrs["idempotency_key"],
        "required_approvals" => attrs["required_approvals"] || 1,
        "approver_ids" => attrs["approver_ids"] || [],
        "ttl_seconds" => attrs["ttl_seconds"] || 86_400
      },
      %{"source_system" => source_system, "tool" => "erp_webhook"}
    )
  end

  defp enqueue_callback(%Envelope{callback_url: url} = env, event)
       when is_binary(url) and url != "" do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %Delivery{}
    |> Delivery.changeset(%{
      envelope_id: env.id,
      event: event,
      status: "pending",
      attempts: 0,
      next_attempt_at: now
    })
    |> Repo.insert()

    :ok
  end

  defp enqueue_callback(_, _), do: :ok

  defp deliver_one(%Delivery{} = delivery) do
    env = delivery.envelope
    payload = callback_payload(env, delivery.event)
    body = Nodeingen.Canonical.encode(payload)
    signature = Nodeingen.safe_sign("erp_callback", env.id, delivery.event, payload)
    hmac = Nodeingen.hmac_sign(body)

    headers = [
      {"content-type", "application/json"},
      {"x-notingen-hmac-sha256", hmac},
      {"x-notingen-signature", (signature && signature.signature) || ""},
      {"x-notingen-payload-hash",
       (signature && signature.payload_hash) || Nodeingen.Canonical.hash(payload)}
    ]

    result =
      with {:ok, safe} <- HttpGuard.prepare(env.callback_url),
           {:ok, resp} <-
             Req.post(
               safe,
               [body: body, headers: headers, receive_timeout: 8_000, retry: false] ++
                 Application.get_env(:e_any_panel, :erp_webhook_req, [])
             ) do
        {:ok, resp.status}
      else
        {:error, reason} -> {:error, reason}
        other -> {:error, other}
      end

    attempts = delivery.attempts + 1

    case result do
      {:ok, status} when status in 200..299 ->
        delivery
        |> Delivery.changeset(%{
          status: "delivered",
          attempts: attempts,
          response_status: status,
          last_error: ""
        })
        |> Repo.update()

      {:ok, status} ->
        fail_or_retry(delivery, attempts, "http_#{status}", status)

      {:error, reason} ->
        fail_or_retry(delivery, attempts, inspect(reason), nil)
    end
  end

  defp fail_or_retry(delivery, attempts, error, status) do
    if attempts >= @max_attempts do
      delivery
      |> Delivery.changeset(%{
        status: "failed",
        attempts: attempts,
        last_error: String.slice(error, 0, 200),
        response_status: status
      })
      |> Repo.update()
    else
      delay = trunc(:math.pow(2, attempts)) * 15
      next = DateTime.utc_now() |> DateTime.add(delay, :second) |> DateTime.truncate(:second)

      delivery
      |> Delivery.changeset(%{
        status: "pending",
        attempts: attempts,
        next_attempt_at: next,
        last_error: String.slice(error, 0, 200),
        response_status: status
      })
      |> Repo.update()
    end
  end

  defp callback_payload(env, event) do
    %{
      "event" => event,
      "id" => env.id,
      "source" => env.source,
      "external_ref" => env.external_ref,
      "idempotency_key" => env.idempotency_key,
      "status" => env.status,
      "vault_request_id" => env.vault_request_id,
      "title" => env.title
    }
  end

  defp refresh_status(env) do
    if env.vault_request_id do
      case VaultRequests.get(env.user_id, env.vault_request_id) do
        {:ok, req} when req.status in ~w(approved denied expired) ->
          if env.status != req.status do
            {:ok, updated} = env |> Envelope.changeset(%{status: req.status}) |> Repo.update()
            updated
          else
            env
          end

        _ ->
          env
      end
    else
      env
    end
  end

  defp find_existing(user_id, key) do
    {:ok, Repo.get_by(Envelope, user_id: user_id, idempotency_key: key)}
  end

  defp require_idempotency(attrs) do
    key = String.trim(to_string(attrs["idempotency_key"] || ""))
    if key == "", do: {:error, :missing_idempotency_key}, else: {:ok, key}
  end

  defp validate_title(""), do: {:error, :missing_title}
  defp validate_title(_), do: :ok

  defp validate_callback(nil), do: :ok

  defp validate_callback(url) do
    case HttpGuard.validate_url(url) do
      {:ok, _} -> :ok
      _ -> {:error, :blocked_callback}
    end
  end

  defp normalize_source(s, _sap) when s in ~w(erp crm bank sap other), do: s
  defp normalize_source("SAP", _sap), do: "sap"

  defp normalize_source(_, sap) do
    if Sap.present?(sap), do: "sap", else: "other"
  end

  defp merge_sap_metadata(metadata, sap) do
    base = sanitize_metadata(metadata)

    if Sap.present?(sap) do
      Map.put(base, "sap", sap)
    else
      base
    end
  end

  defp sanitize_metadata(map) when is_map(map) do
    map
    |> stringify()
    |> Map.drop(["password", "secret", "token", "pin", "private_key"])
  end

  defp sanitize_metadata(_), do: %{}

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v), do: v

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {n, ""} -> n
      _ -> 0
    end
  end

  defp stringify(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end
end
