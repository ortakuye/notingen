defmodule EAnyPanel.Sources.Scheduler do
  @moduledoc """
  Polls connected sources. One account failure does not stop the others.
  Disabled in test.
  """

  use GenServer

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
        EAnyPanel.Sources.sync_due()
      rescue
        _ -> :ok
      end

      schedule()
    end

    {:noreply, state}
  end

  defp schedule, do: Process.send_after(self(), :tick, 60_000)

  defp enabled? do
    Application.get_env(:e_any_panel, __MODULE__, [])
    |> Keyword.get(:enabled, false)
  end
end
