defmodule EAnyPanel.DeployGate do
  @moduledoc """
  Human-approved, SHA-bound deploy requests. API tokens may create a pending
  request; only a registered admin session can approve or reject. The live
  deployer claims a single-use ticket over HTTPS (pull-only, no inbound SSH).
  """

  import Ecto.Query, warn: false

  alias EAnyPanel.Accounts
  alias EAnyPanel.Accounts.User
  alias EAnyPanel.DeployGate.{Request, Ticket}
  alias EAnyPanel.Repo

  @ticket_ttl_seconds 15 * 60
  @log_limit 8_000
  @history_limit 30
  @dry_run_requester "deneme"
  @report_statuses ~w(running succeeded failed rolled_back)

  def ticket_ttl_seconds, do: @ticket_ttl_seconds
  def dry_run_requester, do: @dry_run_requester
  def report_statuses, do: @report_statuses

  def create_request(attrs, requested_by) when is_map(attrs) do
    attrs =
      attrs
      |> stringify()
      |> Map.put("requested_by", requested_by)
      |> Map.put_new("target_app", "notingen")
      |> Map.put_new("risk_level", "medium")
      |> Map.put_new("has_migrations", false)
      |> Map.put_new("summary", "")
      |> Map.drop(["status", "approved_by_user_id", "approved_at", "ticket_jti"])

    %Request{}
    |> Request.create_changeset(attrs)
    |> Repo.insert()
  end

  def create_dry_run(attrs \\ %{}) do
    sha =
      attrs
      |> stringify()
      |> Map.get("commit_sha")
      |> case do
        sha when is_binary(sha) and sha != "" -> sha
        _ -> dry_run_sha()
      end

    create_request(
      %{
        "target_app" => "notingen",
        "branch" => Map.get(stringify(attrs), "branch") || "notingen-server-snapshot-20261211",
        "commit_sha" => sha,
        "title" => Map.get(stringify(attrs), "title") || "Kuru deneme",
        "summary" =>
          Map.get(stringify(attrs), "summary") ||
            "Telefon onayını denemek için kuru istek. Canlı deployer bu kaydı almaz.",
        "risk_level" => "low",
        "has_migrations" => false
      },
      @dry_run_requester
    )
  end

  def dry_run_sha, do: String.duplicate("ab", 20)

  def get(id) do
    case parse_id(id) do
      {:ok, int} -> Repo.get(Request, int)
      :error -> nil
    end
  end

  def list_pending do
    expire_stale!()

    Repo.all(
      from r in Request,
        where: r.status == "pending",
        order_by: [asc: r.inserted_at, asc: r.id]
    )
  end

  def pending_count do
    expire_stale!()
    Repo.aggregate(from(r in Request, where: r.status == "pending"), :count, :id)
  end

  def list_recent(limit \\ @history_limit) do
    expire_stale!()

    Repo.all(
      from r in Request,
        order_by: [desc: r.inserted_at, desc: r.id],
        limit: ^limit
    )
  end

  def approve(id, %User{} = user) do
    expire_stale!()

    cond do
      not Accounts.admin?(user) ->
        {:error, :forbidden}

      true ->
        with {:ok, request} <- fetch_pending(id),
             {:ok, secret} <- gate_secret() do
          now = now()
          expires_at = DateTime.add(now, @ticket_ttl_seconds, :second)
          jti = random_jti()

          request
          |> Ecto.Changeset.change(%{
            status: "approved",
            approved_by_user_id: user.id,
            approved_at: now,
            expires_at: expires_at,
            ticket_jti: jti
          })
          |> Repo.update()
          |> case do
            {:ok, updated} ->
              {:ok, updated, sign_request(updated, secret)}

            error ->
              error
          end
        end
    end
  end

  def approve(_, _), do: {:error, :forbidden}

  def reject(id, %User{} = user) do
    expire_stale!()

    if Accounts.admin?(user) do
      with {:ok, request} <- fetch_pending(id) do
        request
        |> Ecto.Changeset.change(%{status: "rejected"})
        |> Repo.update()
      end
    else
      {:error, :forbidden}
    end
  end

  def reject(_, _), do: {:error, :forbidden}

  def claim(opts \\ %{}) do
    expire_stale!()
    expected_sha = opts |> stringify() |> Map.get("commit_sha") |> blank_to_nil()

    Repo.transaction(fn ->
      now = now()

      request =
        Repo.one(
          from r in Request,
            where: r.status == "approved",
            where: is_nil(r.ticket_consumed_at),
            where: r.expires_at > ^now,
            where: r.requested_by != ^@dry_run_requester,
            order_by: [asc: r.approved_at, asc: r.id],
            limit: 1,
            lock: "FOR UPDATE SKIP LOCKED"
        )

      cond do
        is_nil(request) ->
          Repo.rollback(:none_available)

        is_binary(expected_sha) and request.commit_sha != String.downcase(expected_sha) ->
          Repo.rollback(:sha_mismatch)

        true ->
          {count, rows} =
            Repo.update_all(
              from(r in Request,
                where: r.id == ^request.id and is_nil(r.ticket_consumed_at),
                select: r
              ),
              set: [ticket_consumed_at: now, updated_at: now]
            )

          case {count, rows} do
            {1, [claimed]} ->
              case gate_secret() do
                {:ok, secret} ->
                  ticket = sign_request(claimed, secret)

                  case Ticket.verify(secret, ticket, claimed.commit_sha) do
                    {:ok, _} ->
                      %{
                        request: claimed,
                        ticket: ticket,
                        commit_sha: claimed.commit_sha,
                        branch: claimed.branch,
                        target_app: claimed.target_app
                      }

                    {:error, reason} ->
                      Repo.rollback(reason)
                  end

                {:error, reason} ->
                  Repo.rollback(reason)
              end

            _ ->
              Repo.rollback(:already_consumed)
          end
      end
    end)
    |> case do
      {:ok, payload} -> {:ok, payload}
      {:error, reason} -> {:error, reason}
    end
  end

  def verify_ticket(ticket, expected_sha) do
    expire_stale!()

    with {:ok, secret} <- gate_secret(),
         {:ok, claims} <- Ticket.verify(secret, ticket, expected_sha),
         %Request{} = request <- get(claims.request_id) || {:error, :not_found},
         :ok <- ticket_still_valid?(request, claims) do
      {:ok, claims}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :invalid_ticket}
    end
  end

  def report(id, attrs) when is_map(attrs) do
    attrs = stringify(attrs)
    status = attrs["status"]

    cond do
      status not in @report_statuses ->
        {:error, :invalid_status}

      true ->
        case get(id) do
          nil ->
            {:error, :not_found}

          %Request{ticket_consumed_at: nil} ->
            {:error, :not_claimed}

          %Request{} = request ->
            log = bound_log(attrs["result_log"] || attrs["log"] || request.result_log)

            request
            |> Ecto.Changeset.change(%{
              status: status,
              result_log: log,
              backup_path: blank_to_nil(attrs["backup_path"]) || request.backup_path,
              rollback_image: blank_to_nil(attrs["rollback_image"]) || request.rollback_image
            })
            |> Repo.update()
        end
    end
  end

  def expire_stale! do
    now = now()

    {approved_count, _} =
      Repo.update_all(
        from(r in Request,
          where: r.status == "approved",
          where: not is_nil(r.expires_at),
          where: r.expires_at <= ^now,
          where: is_nil(r.ticket_consumed_at)
        ),
        set: [status: "expired", updated_at: now]
      )

    approved_count
  end

  def github_commit_url(sha) when is_binary(sha) do
    repo = config()[:github_repo] || "ortakuye/notingen"
    "https://github.com/#{repo}/commit/#{sha}"
  end

  def public_map(%Request{} = request) do
    %{
      id: request.id,
      target_app: request.target_app,
      branch: request.branch,
      commit_sha: request.commit_sha,
      title: request.title,
      summary: request.summary,
      risk_level: request.risk_level,
      has_migrations: request.has_migrations,
      requested_by: request.requested_by,
      status: request.status,
      approved_at: iso(request.approved_at),
      expires_at: iso(request.expires_at),
      ticket_consumed_at: iso(request.ticket_consumed_at),
      backup_path: request.backup_path,
      rollback_image: request.rollback_image,
      result_log: request.result_log,
      inserted_at: iso(request.inserted_at),
      updated_at: iso(request.updated_at)
    }
  end

  def gate_secret do
    case config()[:secret] do
      secret when is_binary(secret) and byte_size(secret) >= 16 -> {:ok, secret}
      _ -> {:error, :gate_secret_missing}
    end
  end

  def api_token do
    case config()[:api_token] do
      token when is_binary(token) and token != "" -> token
      _ -> nil
    end
  end

  def deployer_token do
    case config()[:deployer_token] do
      token when is_binary(token) and token != "" -> token
      _ -> nil
    end
  end

  def secure_token_match?(given, expected)
      when is_binary(given) and is_binary(expected) and expected != "" do
    given_hash = :crypto.hash(:sha256, given)
    expected_hash = :crypto.hash(:sha256, expected)
    Plug.Crypto.secure_compare(given_hash, expected_hash)
  end

  def secure_token_match?(_, _), do: false

  defp ticket_still_valid?(%Request{} = request, claims) do
    now = now()

    cond do
      request.ticket_jti != claims.jti ->
        {:error, :invalid_ticket}

      request.commit_sha != claims.commit_sha ->
        {:error, :sha_mismatch}

      request.status == "expired" ->
        {:error, :expired}

      is_nil(request.expires_at) or DateTime.compare(request.expires_at, now) != :gt ->
        {:error, :expired}

      true ->
        :ok
    end
  end

  defp fetch_pending(id) do
    case get(id) do
      %Request{status: "pending"} = request -> {:ok, request}
      %Request{} -> {:error, :not_pending}
      nil -> {:error, :not_found}
    end
  end

  defp sign_request(%Request{} = request, secret) do
    Ticket.sign(secret, %{
      jti: request.ticket_jti,
      request_id: request.id,
      commit_sha: request.commit_sha,
      branch: request.branch,
      target_app: request.target_app,
      exp: DateTime.to_unix(request.expires_at)
    })
  end

  defp bound_log(nil), do: nil

  defp bound_log(log) when is_binary(log) do
    log
    |> redact()
    |> String.slice(0, @log_limit)
  end

  defp bound_log(other), do: other |> to_string() |> bound_log()

  defp redact(log) do
    log
    |> String.replace(~r/(authorization:\s*bearer\s+)\S+/i, "\\1[redacted]")
    |> String.replace(~r/((?:password|secret|token|api[_-]?key)\s*[=:]\s*)\S+/i, "\\1[redacted]")
    |> String.replace(~r/eany_[A-Za-z0-9_\-]+/, "[redacted]")
  end

  defp config do
    Application.get_env(:e_any_panel, __MODULE__, [])
  end

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp random_jti do
    Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
  end

  defp parse_id(id) when is_integer(id), do: {:ok, id}

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {int, ""} -> {:ok, int}
      _ -> :error
    end
  end

  defp parse_id(_), do: :error

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), value}
      {key, value} -> {to_string(key), value}
    end)
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value) when is_binary(value), do: String.trim(value) |> blank_if_empty()
  defp blank_to_nil(value), do: value

  defp blank_if_empty(""), do: nil
  defp blank_if_empty(value), do: value

  defp iso(nil), do: nil
  defp iso(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
end
