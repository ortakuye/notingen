defmodule EAnyPanel.Capabilities.Scheduler do
  @moduledoc """
  Background tick for live triggers, emergency inactivity, signed ERP
  callbacks, and Merkle hash anchors. Never runs on the note write path.
  Disabled in test.
  """

  use GenServer
  require Logger

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def tick_now do
    run_tick()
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
        run_tick()
      rescue
        error -> Logger.warning("capability tick failed: #{Exception.message(error)}")
      end

      schedule()
    end

    {:noreply, state}
  end

  defp run_tick do
    _ = EAnyPanel.LiveTriggers.evaluate_due()
    _ = EAnyPanel.EmergencyVault.evaluate_inactivity()
    _ = EAnyPanel.ErpWebhooks.deliver_pending()
    _ = EAnyPanel.Nodeingen.batch_pending()
    :ok
  end

  defp schedule do
    Process.send_after(self(), :tick, interval())
  end

  defp enabled? do
    Keyword.get(config(), :enabled, false)
  end

  defp interval do
    Keyword.get(config(), :interval_ms, 60_000)
  end

  defp config do
    Application.get_env(:e_any_panel, __MODULE__, [])
  end
end
