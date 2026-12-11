defmodule EAnyPanel.Reminders.Scheduler do
  @moduledoc """
  GenServer tick that marks due reminders and calls `Notifier`.
  Disabled in test. Interval: `REMINDER_CHECK_INTERVAL_MS` (default 60s).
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
        EAnyPanel.Reminders.dispatch_due()
      rescue
        error -> Logger.warning("reminder tick failed: #{Exception.message(error)}")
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
    Keyword.get(config(), :interval_ms, 60_000)
  end

  defp config do
    Application.get_env(:e_any_panel, __MODULE__, [])
  end
end
