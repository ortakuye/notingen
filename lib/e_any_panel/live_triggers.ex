defmodule EAnyPanel.LiveTriggers do
  @moduledoc """
  Optional note rules evaluated by a background tick. The editor stays simple;
  a fired rule opens an approval card or inbox notice.
  """

  import Ecto.Query
  alias EAnyPanel.{Capabilities, Content, Hub, Repo, VaultRequests}
  alias EAnyPanel.LiveTriggers.Trigger

  def create(user_id, page_id, attrs) do
    attrs = stringify(attrs)

    with :ok <- Capabilities.require_enabled(user_id, "live_triggers"),
         {:ok, page} <- fetch_page(user_id, page_id) do
      kind = attrs["kind"] || "date_before"
      config = stringify(attrs["config"] || attrs)

      %Trigger{user_id: user_id, page_id: page.id}
      |> Trigger.changeset(%{
        page_id: page.id,
        kind: kind,
        config:
          Map.take(config, [
            "days_before",
            "due_at",
            "threshold",
            "currency",
            "interval_hours",
            "title"
          ]),
        enabled: true,
        next_fire_at: initial_next(kind, config)
      })
      |> Repo.insert()
    else
      error -> error
    end
  end

  def list_for_page(user_id, page_id) do
    Repo.all(
      from t in Trigger,
        where: t.user_id == ^user_id and t.page_id == ^page_id,
        order_by: [asc: t.id]
    )
  end

  def evaluate_due(now \\ DateTime.utc_now()) do
    now = DateTime.truncate(now, :second)

    triggers =
      Repo.all(from t in Trigger, where: t.enabled == true, preload: [:page])

    Enum.reduce(triggers, 0, fn trigger, acc ->
      if Capabilities.enabled?(trigger.user_id, "live_triggers") and due?(trigger, now) do
        fire(trigger, now)
        acc + 1
      else
        acc
      end
    end)
  end

  defp due?(%Trigger{kind: "recurring"} = trigger, now) do
    case trigger.next_fire_at do
      %DateTime{} = at -> DateTime.compare(at, now) != :gt
      _ -> true
    end
  end

  defp due?(%Trigger{kind: "date_before"} = trigger, now) do
    days = parse_int(trigger.config["days_before"], 1)
    due = parse_datetime(trigger.config["due_at"]) || page_due(trigger)

    case due do
      %DateTime{} = at ->
        fire_at = DateTime.add(at, -days * 86_400, :second)
        DateTime.compare(fire_at, now) != :gt and not recently_fired?(trigger, now)

      _ ->
        false
    end
  end

  defp due?(%Trigger{kind: "price_threshold"} = trigger, now) do
    threshold = parse_float(trigger.config["threshold"])
    last = latest_price(trigger)

    is_number(threshold) and is_number(last) and last <= threshold and
      not recently_fired?(trigger, now)
  end

  defp due?(_, _), do: false

  defp fire(trigger, now) do
    title =
      trigger.config["title"] ||
        "Canlı kural: #{(trigger.page && trigger.page.title) || "not"}"

    {:ok, req} =
      VaultRequests.create(
        trigger.user_id,
        %{
          "item_kind" => "approval",
          "title" => title,
          "purpose" => "Canlı not kuralı tetiklendi (#{trigger.kind})",
          "scope" => "approve",
          "delivery_mode" => "none",
          "source_system" => "manual",
          "source_ref" => "live_trigger:#{trigger.id}",
          "ttl_seconds" => 86_400
        },
        %{"tool" => "live_triggers"}
      )

    next =
      if trigger.kind == "recurring" do
        hours = parse_int(trigger.config["interval_hours"], 24)
        DateTime.add(now, hours * 3600, :second)
      else
        nil
      end

    trigger
    |> Trigger.changeset(%{last_fired_at: now, next_fire_at: next})
    |> Repo.update()

    _ =
      EAnyPanel.Nodeingen.safe_sign("live_trigger", trigger.id, "fired", %{
        "trigger_id" => trigger.id,
        "vault_request_id" => req.id,
        "kind" => trigger.kind
      })

    :ok
  rescue
    _ -> :error
  end

  defp recently_fired?(%Trigger{last_fired_at: nil}, _), do: false

  defp recently_fired?(%Trigger{last_fired_at: at}, now) do
    DateTime.diff(now, at, :second) < 3600
  end

  defp page_due(trigger) do
    Content.list_blocks(trigger.user_id, trigger.page_id)
    |> Enum.find_value(fn block -> block.due_at end)
  end

  defp latest_price(trigger) do
    Content.list_blocks(trigger.user_id, trigger.page_id)
    |> Enum.find_value(fn
      %{type: "price_watch", attrs: attrs} ->
        parse_float(attrs["last_price"] || attrs["target_price"])

      _ ->
        nil
    end)
  end

  defp initial_next("recurring", config) do
    hours = parse_int(config["interval_hours"], 24)
    DateTime.utc_now() |> DateTime.add(hours * 3600, :second) |> DateTime.truncate(:second)
  end

  defp initial_next(_, _), do: nil

  defp parse_datetime(%DateTime{} = dt), do: dt

  defp parse_datetime(s) when is_binary(s) do
    case DateTime.from_iso8601(s) do
      {:ok, dt, _} ->
        dt

      _ ->
        case Date.from_iso8601(s) do
          {:ok, date} -> DateTime.new!(date, ~T[09:00:00], "Etc/UTC")
          _ -> nil
        end
    end
  end

  defp parse_datetime(_), do: nil

  defp parse_int(n, _) when is_integer(n), do: n

  defp parse_int(s, default) when is_binary(s) do
    case Integer.parse(s) do
      {n, _} -> n
      _ -> default
    end
  end

  defp parse_int(_, default), do: default

  defp parse_float(n) when is_number(n), do: n * 1.0

  defp parse_float(s) when is_binary(s) do
    case Float.parse(s) do
      {n, _} -> n
      _ -> nil
    end
  end

  defp parse_float(_), do: nil

  defp stringify(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), stringify_val(v)}
      {k, v} -> {to_string(k), stringify_val(v)}
    end)
  end

  defp stringify(other), do: other
  defp stringify_val(v) when is_map(v), do: stringify(v)
  defp stringify_val(v), do: v

  defp fetch_page(user_id, page_id) do
    {:ok, Hub.get!(user_id, page_id)}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end
end
