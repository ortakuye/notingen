defmodule EAnyPanel.Infra.Metrics do
  @moduledoc """
  Best-effort host metrics via Netdata HTTP API when metrics_url is set.

  Failures return {:error, reason} — UI falls back to open-in-browser widgets.
  """

  @timeout 4_000

  def fetch(nil), do: {:error, :no_url}
  def fetch(""), do: {:error, :no_url}

  def fetch(metrics_url) when is_binary(metrics_url) do
    base = String.trim_trailing(metrics_url, "/")

    with {:ok, info} <- get_json(base <> "/api/v1/info"),
         {:ok, ram} <-
           get_json(base <> "/api/v1/data?chart=system.ram&after=-90&points=1&format=json"),
         {:ok, load} <-
           get_json(base <> "/api/v1/data?chart=system.load&after=-90&points=1&format=json") do
      {:ok,
       %{
         source: :netdata,
         host:
           Map.get(info, "mirrored_hosts") |> List.wrap() |> List.first() ||
             Map.get(info, "uid"),
         collectors: Map.get(info, "collectors_available") || Map.get(info, "charts"),
         ram: summarize_ram(ram),
         load: summarize_load(load),
         fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  defp get_json(url) do
    case Req.get(url, receive_timeout: @timeout, decode_body: true) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, map} -> {:ok, map}
          _ -> {:error, :bad_json}
        end

      {:ok, %{status: status}} ->
        {:error, {:http, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error -> {:error, error}
  end

  defp summarize_ram(%{"labels" => labels, "data" => [row | _]}) when is_list(labels) do
    pairs = Enum.zip(labels, row) |> Map.new()

    free = Map.get(pairs, "free") || Map.get(pairs, "available")
    used = Map.get(pairs, "used")
    cached = Map.get(pairs, "cached")

    %{
      free_mib: number(free),
      used_mib: number(used),
      cached_mib: number(cached)
    }
  end

  defp summarize_ram(_), do: %{}

  defp summarize_load(%{"labels" => labels, "data" => [row | _]}) when is_list(labels) do
    pairs = Enum.zip(labels, row) |> Map.new()

    %{
      load1: number(Map.get(pairs, "load1")),
      load5: number(Map.get(pairs, "load5")),
      load15: number(Map.get(pairs, "load15"))
    }
  end

  defp summarize_load(_), do: %{}

  defp number(nil), do: nil
  defp number(n) when is_number(n), do: Float.round(n * 1.0, 1)
  defp number(_), do: nil
end
