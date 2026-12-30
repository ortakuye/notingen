defmodule EAnyPanel.MembershipQuotas.AntigravityCli do
  @moduledoc """
  Reads membership quota from the official Antigravity CLI when it is already
  installed and signed in on this machine. Does not install the CLI, store
  tokens, or call undocumented HTTP endpoints.
  """

  @timeout_ms 15_000
  @epoch "1970-01-01T00:00:00Z"

  @bucket_windows %{
    "gemini-weekly" => "gemini_weekly",
    "gemini-5h" => "gemini_5h",
    "3p-weekly" => "partner_weekly",
    "3p-5h" => "partner_5h"
  }

  def fetch do
    runner().()
  end

  def parse(payload) when is_binary(payload) do
    case Jason.decode(payload) do
      {:ok, map} when is_map(map) -> parse(map)
      _ -> {:error, :unrecognized_payload}
    end
  end

  def parse(map) when is_map(map) do
    groups = groups_from(map)

    windows =
      groups
      |> Enum.flat_map(&buckets_from/1)
      |> Enum.map(&window_from_bucket/1)
      |> Enum.reject(&is_nil/1)

    if windows == [] do
      {:error, :no_quota_fields}
    else
      {:ok, windows}
    end
  end

  def parse(_), do: {:error, :unrecognized_payload}

  defp runner do
    :e_any_panel
    |> Application.get_env(__MODULE__, [])
    |> Keyword.get(:runner, &default_run/0)
  end

  defp default_run do
    case System.find_executable("agy") do
      nil ->
        {:error, :cli_missing}

      path ->
        run_cli(path)
    end
  end

  defp run_cli(path) do
    task =
      Task.async(fn ->
        System.cmd(path, ["usage", "--json"], stderr_to_stdout: true)
      end)

    case Task.yield(task, @timeout_ms) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, 0}} ->
        parse(output)

      {:ok, {_output, _code}} ->
        {:error, :cli_failed}

      nil ->
        {:error, :cli_timeout}
    end
  rescue
    _ -> {:error, :cli_failed}
  end

  defp groups_from(map) do
    cond do
      is_list(get_in(map, ["command", "data", "groups"])) ->
        get_in(map, ["command", "data", "groups"])

      is_list(get_in(map, ["data", "groups"])) ->
        get_in(map, ["data", "groups"])

      is_list(map["groups"]) ->
        map["groups"]

      true ->
        []
    end
  end

  defp buckets_from(%{"buckets" => buckets}) when is_list(buckets), do: buckets
  defp buckets_from(_), do: []

  defp window_from_bucket(bucket) when is_map(bucket) do
    id = bucket["id"] || bucket[:id]
    window_key = window_key_for(id)
    percent = remaining_percent(bucket)
    resets_at = parse_reset(bucket["reset_time"] || bucket[:reset_time])

    if is_binary(window_key) and (not is_nil(percent) or not is_nil(resets_at)) do
      %{
        window_key: window_key,
        remaining_percent: percent,
        remaining_amount: nil,
        remaining_unit: if(percent, do: "percent", else: nil),
        resets_at: resets_at,
        timezone: "UTC"
      }
    else
      nil
    end
  end

  defp window_from_bucket(_), do: nil

  defp window_key_for(id) when is_binary(id) do
    Map.get(@bucket_windows, id) || sanitize_key(id)
  end

  defp window_key_for(_), do: nil

  defp sanitize_key(id) do
    key =
      id
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9_]+/, "_")
      |> String.trim("_")

    if key == "", do: nil, else: key
  end

  defp remaining_percent(bucket) do
    fraction = bucket["remaining_fraction"] || bucket[:remaining_fraction]
    percent = bucket["remaining_percent"] || bucket[:remaining_percent]

    cond do
      is_number(fraction) and fraction >= 0 and fraction <= 1 ->
        Float.round(fraction * 100.0, 2)

      is_number(percent) and percent >= 0 and percent <= 100 ->
        Float.round(percent * 1.0, 2)

      true ->
        nil
    end
  end

  defp parse_reset(nil), do: nil
  defp parse_reset(""), do: nil
  defp parse_reset(@epoch), do: nil

  defp parse_reset(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _offset} -> DateTime.truncate(datetime, :second)
      _ -> nil
    end
  end

  defp parse_reset(_), do: nil
end
