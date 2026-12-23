defmodule EAnyPanel.MembershipQuotas do
  @moduledoc """
  Personal membership quota tracker for Cursor, ChatGPT, and Google Antigravity.

  Remaining amounts are stored only when a supported source or the owner
  supplies them. Missing values stay empty. Developer API billing is never
  treated as membership quota.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.LocalTime
  alias EAnyPanel.MembershipQuotas.{AntigravityCli, Catalog, ProviderStatus, Window}

  @stale_after_seconds 24 * 60 * 60
  @weekly_alert_seconds 24 * 60 * 60
  @five_hour_alert_seconds 90 * 60

  def catalog, do: Catalog.providers()

  def ensure_defaults!(user_id) when is_integer(user_id) do
    Enum.each(Catalog.providers(), fn provider ->
      upsert_provider_status(user_id, provider.id, %{})

      Enum.each(provider.windows, fn window ->
        unless Repo.get_by(Window,
                 user_id: user_id,
                 provider: provider.id,
                 window_key: window.key
               ) do
          %Window{user_id: user_id}
          |> Window.changeset(%{
            provider: provider.id,
            window_key: window.key,
            label: window.label,
            kind: window.kind,
            timezone: "Europe/Istanbul",
            value_source: "none"
          })
          |> Repo.insert()
        end
      end)
    end)

    :ok
  end

  def list_for(user_id) when is_integer(user_id) do
    ensure_defaults!(user_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    statuses =
      Repo.all(from s in ProviderStatus, where: s.user_id == ^user_id)
      |> Map.new(&{&1.provider, &1})

    windows =
      Repo.all(
        from w in Window,
          where: w.user_id == ^user_id,
          order_by: [asc: w.provider, asc: w.id]
      )
      |> Enum.group_by(& &1.provider)

    Enum.map(Catalog.providers(), fn provider ->
      status = Map.get(statuses, provider.id)
      provider_windows = Map.get(windows, provider.id, [])

      %{
        id: provider.id,
        label: provider.label,
        official_check: provider.official_check,
        official_url: provider.official_url,
        auto?: provider.auto?,
        auto_reason: provider.auto_reason,
        auto_status: (status && status.auto_status) || "unchecked",
        auto_detail: (status && status.auto_detail) || provider.auto_reason,
        last_checked_at: status && status.last_checked_at,
        windows: Enum.map(provider_windows, &decorate_window(&1, now))
      }
    end)
  end

  def approaching(user_id) when is_integer(user_id) do
    user_id
    |> list_for()
    |> Enum.flat_map(fn provider ->
      provider.windows
      |> Enum.filter(& &1.alert?)
      |> Enum.map(&Map.put(&1, :provider_label, provider.label))
    end)
  end

  def save_manual(user_id, provider, window_key, attrs)
      when is_integer(user_id) and is_binary(provider) and is_binary(window_key) do
    ensure_defaults!(user_id)

    with true <- Catalog.known?(provider),
         %Window{} = row <-
           Repo.get_by(Window, user_id: user_id, provider: provider, window_key: window_key),
         {:ok, parsed} <- parse_manual(attrs) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      row
      |> Window.changeset(
        Map.merge(parsed, %{
          value_source: "manual",
          last_value_at: now
        })
      )
      |> Repo.update()
    else
      false -> {:error, :unknown_provider}
      nil -> {:error, :unknown_window}
      {:error, reason} -> {:error, reason}
    end
  end

  def refresh(user_id) when is_integer(user_id) do
    ensure_defaults!(user_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    results =
      Enum.map(Catalog.providers(), fn provider ->
        {provider.id, refresh_provider(user_id, provider, now)}
      end)

    {:ok, Map.new(results)}
  end

  def format_reset(nil, _timezone), do: nil

  def format_reset(%DateTime{} = datetime, "UTC") do
    Calendar.strftime(datetime, "%d.%m.%Y %H:%M") <> " UTC"
  end

  def format_reset(%DateTime{} = datetime, _timezone) do
    LocalTime.format(datetime) <> " Europe/Istanbul"
  end

  def format_updated(nil), do: "Henüz yok"

  def format_updated(%DateTime{} = datetime) do
    LocalTime.format(datetime) <> " Europe/Istanbul"
  end

  defp refresh_provider(user_id, %{id: "antigravity"} = provider, now) do
    case AntigravityCli.fetch() do
      {:ok, windows} ->
        Enum.each(windows, &apply_cli_window(user_id, &1, now))

        upsert_provider_status(user_id, provider.id, %{
          auto_status: "ok",
          auto_detail: "Antigravity CLI üyelik kotasını verdi.",
          last_checked_at: now
        })

        :ok

      {:error, reason} ->
        {status, detail} = cli_error(reason)

        upsert_provider_status(user_id, provider.id, %{
          auto_status: status,
          auto_detail: detail,
          last_checked_at: now
        })

        {:error, reason}
    end
  end

  defp refresh_provider(user_id, provider, now) do
    upsert_provider_status(user_id, provider.id, %{
      auto_status: "unsupported",
      auto_detail: provider.auto_reason,
      last_checked_at: now
    })

    {:error, :unsupported}
  end

  defp apply_cli_window(user_id, attrs, now) do
    window_key = attrs.window_key

    row =
      case Repo.get_by(Window,
             user_id: user_id,
             provider: "antigravity",
             window_key: window_key
           ) do
        nil ->
          label =
            case Catalog.window("antigravity", window_key) do
              %{label: label} -> label
              _ -> window_key
            end

          %Window{user_id: user_id}
          |> Window.changeset(%{
            provider: "antigravity",
            window_key: window_key,
            label: label,
            kind: "included",
            timezone: "UTC",
            value_source: "none"
          })
          |> Repo.insert!()

        existing ->
          existing
      end

    row
    |> Window.changeset(%{
      remaining_percent: attrs.remaining_percent,
      remaining_amount: attrs.remaining_amount,
      remaining_unit: attrs.remaining_unit,
      resets_at: attrs.resets_at,
      timezone: attrs.timezone || "UTC",
      value_source: "agy_cli",
      last_value_at: now
    })
    |> Repo.update()
  end

  defp cli_error(:cli_missing) do
    {"unavailable",
     "Antigravity CLI bu makinede yok. Kurulum yapılmadı. Kotayı resmi uygulamadan okuyup elle kaydedin."}
  end

  defp cli_error(:cli_timeout) do
    {"error", "Antigravity CLI zaman aşımına uğradı. Eski değer duruyor; yeni sayı uydurulmadı."}
  end

  defp cli_error(:cli_failed) do
    {"error",
     "Antigravity CLI kota okuyamadı. Oturum veya komut başarısız. Eski değer duruyor; yeni sayı uydurulmadı."}
  end

  defp cli_error(:no_quota_fields) do
    {"error",
     "Antigravity CLI yanıtında kalan kota alanı yok. Değer yazılmadı. Elle güncelleyebilirsiniz."}
  end

  defp cli_error(:unrecognized_payload) do
    {"error", "Antigravity CLI yanıtı tanınmadı. Değer yazılmadı. Elle güncelleyebilirsiniz."}
  end

  defp cli_error(_reason) do
    {"error", "Otomatik okuma başarısız. Eski değer duruyor; yeni sayı uydurulmadı."}
  end

  defp parse_manual(attrs) when is_map(attrs) do
    timezone = normalize_timezone(attrs["timezone"] || attrs[:timezone])
    percent = parse_percent(attrs["remaining_percent"] || attrs[:remaining_percent])
    amount = blank_to_nil(attrs["remaining_amount"] || attrs[:remaining_amount])
    unit = blank_to_nil(attrs["remaining_unit"] || attrs[:remaining_unit])
    notes = to_string(attrs["notes"] || attrs[:notes] || "")
    reset_input = attrs["resets_at"] || attrs[:resets_at]

    with {:ok, percent} <- percent,
         {:ok, resets_at} <- parse_reset_input(reset_input, timezone),
         :ok <- require_some_value(percent, amount, resets_at) do
      {:ok,
       %{
         remaining_percent: percent,
         remaining_amount: amount,
         remaining_unit: unit || if(percent, do: "percent", else: nil),
         resets_at: resets_at,
         timezone: timezone,
         notes: notes
       }}
    end
  end

  defp parse_manual(_), do: {:error, :invalid}

  defp require_some_value(nil, nil, nil), do: {:error, :empty}
  defp require_some_value(_, _, _), do: :ok

  defp parse_percent(nil), do: {:ok, nil}
  defp parse_percent(""), do: {:ok, nil}

  defp parse_percent(value) when is_number(value) do
    if value >= 0 and value <= 100, do: {:ok, value * 1.0}, else: {:error, :invalid_percent}
  end

  defp parse_percent(value) when is_binary(value) do
    trimmed = String.trim(value)

    cond do
      trimmed == "" ->
        {:ok, nil}

      true ->
        case Float.parse(trimmed) do
          {number, ""} -> parse_percent(number)
          _ -> {:error, :invalid_percent}
        end
    end
  end

  defp parse_percent(_), do: {:error, :invalid_percent}

  defp parse_reset_input(nil, _timezone), do: {:ok, nil}
  defp parse_reset_input("", _timezone), do: {:ok, nil}

  defp parse_reset_input(value, "UTC") when is_binary(value) do
    trimmed = String.trim(value)
    iso = if byte_size(trimmed) == 16, do: trimmed <> ":00", else: trimmed

    case NaiveDateTime.from_iso8601(iso) do
      {:ok, naive} -> {:ok, DateTime.from_naive!(naive, "Etc/UTC") |> DateTime.truncate(:second)}
      _ -> {:error, :invalid_reset}
    end
  end

  defp parse_reset_input(value, _timezone) when is_binary(value) do
    case LocalTime.from_istanbul_input(value) do
      {:ok, datetime} -> {:ok, datetime}
      _ -> {:error, :invalid_reset}
    end
  end

  defp parse_reset_input(_, _), do: {:error, :invalid_reset}

  defp normalize_timezone("UTC"), do: "UTC"
  defp normalize_timezone(_), do: "Europe/Istanbul"

  defp blank_to_nil(nil), do: nil

  defp blank_to_nil(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp blank_to_nil(value), do: to_string(value)

  defp decorate_window(%Window{} = window, now) do
    remaining_known? = not is_nil(window.remaining_percent) or not is_nil(window.remaining_amount)
    stale? = stale?(window, now)
    reset_passed? = reset_passed?(window.resets_at, now)
    alert? = alert?(window, now, remaining_known?, reset_passed?)

    %{
      id: window.id,
      provider: window.provider,
      window_key: window.window_key,
      label: window.label,
      kind: window.kind,
      remaining_percent: window.remaining_percent,
      remaining_amount: window.remaining_amount,
      remaining_unit: window.remaining_unit,
      remaining_known?: remaining_known?,
      remaining_label: remaining_label(window),
      resets_at: window.resets_at,
      timezone: window.timezone,
      reset_label: format_reset(window.resets_at, window.timezone),
      value_source: window.value_source,
      source_label: source_label(window.value_source),
      notes: window.notes,
      last_value_at: window.last_value_at,
      updated_label: format_updated(window.last_value_at),
      stale?: stale?,
      reset_passed?: reset_passed?,
      alert?: alert?,
      status_label: status_label(window, remaining_known?, stale?, reset_passed?)
    }
  end

  defp remaining_label(%Window{remaining_percent: percent}) when is_number(percent) do
    trimmed =
      if percent == Float.round(percent, 0) do
        :erlang.float_to_binary(percent, decimals: 0)
      else
        :erlang.float_to_binary(percent, decimals: 2)
      end

    "%#{trimmed} kaldı"
  end

  defp remaining_label(%Window{remaining_amount: amount, remaining_unit: unit})
       when is_binary(amount) do
    [amount, unit_label(unit)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join(" ")
    |> Kernel.<>(" kaldı")
  end

  defp remaining_label(_), do: "Kalan kota girilmedi"

  defp unit_label("percent"), do: "%"
  defp unit_label("count"), do: "adet"
  defp unit_label("tokens"), do: "token"
  defp unit_label("usd"), do: "USD"
  defp unit_label("other"), do: ""
  defp unit_label(_), do: ""

  defp source_label("manual"), do: "Elle kayıt"
  defp source_label("agy_cli"), do: "Antigravity CLI"
  defp source_label(_), do: "Kaynak yok"

  defp status_label(_window, false, _stale?, _reset_passed?), do: "Değer yok"
  defp status_label(_window, true, _stale?, true), do: "Sıfırlanma zamanı geçti"
  defp status_label(_window, true, true, _), do: "Eski veri"
  defp status_label(_window, true, false, _), do: "Güncel"

  defp stale?(%Window{last_value_at: nil}, _now), do: false

  defp stale?(%Window{last_value_at: last}, now) do
    DateTime.diff(now, last, :second) > @stale_after_seconds
  end

  defp reset_passed?(nil, _now), do: false

  defp reset_passed?(%DateTime{} = resets_at, now) do
    DateTime.compare(resets_at, now) != :gt
  end

  defp alert?(%Window{kind: "credit"}, _now, _remaining_known?, _reset_passed?), do: false
  defp alert?(_window, _now, false, _reset_passed?), do: false
  defp alert?(_window, _now, true, true), do: true

  defp alert?(%Window{resets_at: %DateTime{} = resets_at, window_key: key}, now, true, false) do
    seconds = DateTime.diff(resets_at, now, :second)
    seconds >= 0 and seconds <= alert_window_seconds(key)
  end

  defp alert?(_, _, _, _), do: false

  defp alert_window_seconds(key) when key in ["five_hour", "gemini_5h", "partner_5h"],
    do: @five_hour_alert_seconds

  defp alert_window_seconds(_), do: @weekly_alert_seconds

  defp upsert_provider_status(user_id, provider, attrs) do
    row =
      case Repo.get_by(ProviderStatus, user_id: user_id, provider: provider) do
        nil -> %ProviderStatus{user_id: user_id}
        existing -> existing
      end

    defaults = %{
      provider: provider,
      auto_status: row.auto_status || "unchecked",
      auto_detail: row.auto_detail || ""
    }

    row
    |> ProviderStatus.changeset(Map.merge(defaults, attrs))
    |> Repo.insert_or_update()
  end
end
