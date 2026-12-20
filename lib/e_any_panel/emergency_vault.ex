defmodule EAnyPanel.EmergencyVault do
  @moduledoc """
  Opt-in N-of-M emergency / digital-legacy rule. Unlock never returns
  plaintext secrets. Trustees only receive a recovery authorization.
  """

  import Ecto.Query
  alias EAnyPanel.{Accounts, Capabilities, Repo, VaultRequests}
  alias EAnyPanel.EmergencyVault.{Rule, Trustee}

  def create_rule(user_id, attrs) do
    attrs = stringify(attrs)

    with :ok <- Capabilities.require_enabled(user_id, "emergency_vault"),
         {:ok, trustee_ids} <-
           normalize_trustees(user_id, attrs["approver_ids"] || attrs["trustee_ids"]),
         required <- parse_int(attrs["required_approvals"], 2),
         :ok <- quorum_ok(required, trustee_ids) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      Repo.transaction(fn ->
        {:ok, rule} =
          %Rule{user_id: user_id}
          |> Rule.changeset(%{
            page_id: parse_optional_id(attrs["page_id"]),
            label: attrs["label"] || "Acil kasa",
            required_approvals: required,
            inactivity_days: parse_optional_int(attrs["inactivity_days"]),
            cancel_window_hours: parse_int(attrs["cancel_window_hours"], 24),
            last_checkin_at: now,
            status: "armed"
          })
          |> Repo.insert()

        Enum.each(trustee_ids, fn uid ->
          %Trustee{}
          |> Trustee.changeset(%{rule_id: rule.id, user_id: uid})
          |> Repo.insert!()
        end)

        public(preload(rule))
      end)
    end
  end

  def list_rules(user_id) do
    Repo.all(
      from r in Rule,
        where: r.user_id == ^user_id,
        order_by: [desc: r.id],
        preload: [trustees: :user]
    )
    |> Enum.map(&public/1)
  end

  def checkin(user_id, rule_id) do
    with {:ok, rule} <- owned_rule(user_id, rule_id) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      {:ok, updated} =
        rule
        |> Rule.changeset(%{
          last_checkin_at: now,
          status: if(rule.status == "pending_unlock", do: "armed", else: rule.status),
          unlock_requested_at: nil
        })
        |> Repo.update()

      {:ok, public(preload(updated))}
    end
  end

  def request_unlock(actor_id, rule_id) do
    with {:ok, rule} <- trustee_or_owner(actor_id, rule_id),
         :ok <- Capabilities.require_enabled(rule.user_id, "emergency_vault"),
         :ok <- unlock_allowed?(rule) do
      trustee_ids = Enum.map(rule.trustees, & &1.user_id)

      {:ok, req} =
        VaultRequests.create(
          rule.user_id,
          %{
            "item_kind" => "approval",
            "title" => "Acil kasa: #{rule.label}",
            "purpose" => "N-of-M vasi açılışı. Sırlar bu kartta yoktur.",
            "scope" => "approve",
            "delivery_mode" => "none",
            "source_system" => "manual",
            "source_ref" => "emergency_vault:#{rule.id}",
            "required_approvals" => rule.required_approvals,
            "approver_ids" => trustee_ids,
            "ttl_seconds" => 86_400
          },
          %{"tool" => "emergency_vault"}
        )

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      {:ok, updated} =
        rule
        |> Rule.changeset(%{
          status: "pending_unlock",
          vault_request_id: req.id,
          unlock_requested_at: now
        })
        |> Repo.update()

      {:ok, public(preload(updated))}
    end
  end

  def recovery_inventory(actor_id, rule_id) do
    with {:ok, rule} <- trustee_or_owner(actor_id, rule_id),
         :ok <- ensure_unlocked(rule) do
      items =
        Repo.all(
          from p in EAnyPanel.PersonalPassword,
            where: p.user_id == ^rule.user_id,
            order_by: [asc: p.title, asc: p.id],
            select: %{id: p.id, title: p.title}
        )
        |> Enum.map(fn item -> Map.put(item, :has_secret?, true) end)

      {:ok, %{rule_id: rule.id, items: items, secrets: :withheld}}
    end
  rescue
    _ -> {:error, :unavailable}
  end

  def evaluate_inactivity(now \\ DateTime.utc_now()) do
    now = DateTime.truncate(now, :second)

    rules =
      Repo.all(
        from r in Rule,
          where: r.status == "armed" and not is_nil(r.inactivity_days),
          preload: [:trustees]
      )

    Enum.reduce(rules, 0, fn rule, acc ->
      if Capabilities.enabled?(rule.user_id, "emergency_vault") and inactive?(rule, now) do
        _ = request_unlock(rule.user_id, rule.id)
        acc + 1
      else
        acc
      end
    end)
  end

  def on_request_resolved(req) do
    case Repo.get_by(Rule, vault_request_id: req.id) do
      nil ->
        :ok

      rule ->
        status =
          case req.status do
            "approved" -> maybe_unlock_after_window(rule)
            "denied" -> "armed"
            _ -> rule.status
          end

        if status != rule.status do
          rule |> Rule.changeset(%{status: status}) |> Repo.update()
        end

        :ok
    end
  rescue
    _ -> :ok
  end

  def public(%Rule{} = rule) do
    trustees =
      case rule.trustees do
        list when is_list(list) ->
          Enum.map(list, fn t ->
            %{user_id: t.user_id, email: t.user && t.user.email}
          end)

        _ ->
          []
      end

    %{
      id: rule.id,
      label: rule.label,
      page_id: rule.page_id,
      required_approvals: rule.required_approvals,
      inactivity_days: rule.inactivity_days,
      cancel_window_hours: rule.cancel_window_hours,
      last_checkin_at: rule.last_checkin_at,
      status: rule.status,
      vault_request_id: rule.vault_request_id,
      trustees: trustees
    }
  end

  defp maybe_unlock_after_window(rule) do
    hours = rule.cancel_window_hours || 24

    cond do
      is_nil(rule.unlock_requested_at) ->
        "unlocked"

      DateTime.diff(DateTime.utc_now(), rule.unlock_requested_at, :hour) >= hours ->
        "unlocked"

      true ->
        "pending_unlock"
    end
  end

  defp inactive?(rule, now) do
    days = rule.inactivity_days || 0
    days > 0 and DateTime.diff(now, rule.last_checkin_at, :second) >= days * 86_400
  end

  defp unlock_allowed?(%Rule{status: "armed"}), do: :ok
  defp unlock_allowed?(%Rule{status: "pending_unlock"}), do: {:error, :already_pending}
  defp unlock_allowed?(_), do: {:error, :not_armed}

  defp ensure_unlocked(%Rule{status: "unlocked"}), do: :ok
  defp ensure_unlocked(_), do: {:error, :locked}

  defp owned_rule(user_id, id) do
    case Repo.get_by(Rule, id: parse_int(id, 0), user_id: user_id) do
      nil -> {:error, :not_found}
      rule -> {:ok, preload(rule)}
    end
  end

  defp trustee_or_owner(actor_id, id) do
    rule = Repo.get(Rule, parse_int(id, 0)) |> preload()

    cond do
      is_nil(rule) -> {:error, :not_found}
      rule.user_id == actor_id -> {:ok, rule}
      Enum.any?(rule.trustees, &(&1.user_id == actor_id)) -> {:ok, rule}
      true -> {:error, :forbidden}
    end
  end

  defp preload(nil), do: nil
  defp preload(rule), do: Repo.preload(rule, trustees: :user)

  defp normalize_trustees(owner_id, ids) do
    parsed =
      ids
      |> List.wrap()
      |> Enum.map(&parse_int(&1, 0))
      |> Enum.filter(&(&1 > 0 and &1 != owner_id))
      |> Enum.uniq()

    existing = Enum.filter(parsed, &Accounts.get_user/1)

    if existing == [] do
      {:error, :missing_trustees}
    else
      {:ok, existing}
    end
  end

  defp quorum_ok(required, trustees) do
    if required > length(trustees), do: {:error, :required_exceeds_trustees}, else: :ok
  end

  defp parse_optional_id(nil), do: nil
  defp parse_optional_id(""), do: nil
  defp parse_optional_id(v), do: parse_int(v, nil)

  defp parse_optional_int(nil), do: nil
  defp parse_optional_int(""), do: nil
  defp parse_optional_int(v), do: parse_int(v, nil)

  defp parse_int(n, _) when is_integer(n), do: n

  defp parse_int(s, default) when is_binary(s) do
    case Integer.parse(s) do
      {n, _} -> n
      _ -> default
    end
  end

  defp parse_int(_, default), do: default

  defp stringify(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end
end
