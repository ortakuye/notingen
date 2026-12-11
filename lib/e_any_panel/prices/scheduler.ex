defmodule EAnyPanel.Prices.Scheduler do
  @moduledoc """
  Periodically refreshes tracked product prices.
  Disabled in test. Interval: `PRICE_CHECK_INTERVAL_MS` (default 6 hours).
  Each tick checks at most 10 stale products.
  """

  use GenServer
  require Logger

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    if enabled?(), do: schedule()
    {:ok, %{}}
  end

  @impl true
  def handle_info(:tick, state) do
    if enabled?() do
      try do
        EAnyPanel.Prices.check_stale(10)
      rescue
        error -> Logger.warning("price tick failed: #{Exception.message(error)}")
      end

      schedule()
    end

    {:noreply, state}
  end

  defp schedule do
    Process.send_after(self(), :tick, interval())
  end

  defp enabled? do
    Keyword.get(config(), :enabled, false)
  end

  defp interval do
    Keyword.get(config(), :interval_ms, 6 * 60 * 60 * 1000)
  end

  defp config do
    Application.get_env(:e_any_panel, __MODULE__, [])
  end
end
