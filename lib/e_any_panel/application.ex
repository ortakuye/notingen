defmodule EAnyPanel.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    case File.mkdir_p(EAnyPanel.Documents.root()) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.warning("NOTINGEN files dir unavailable: #{inspect(reason)}")
    end

    children = [
      EAnyPanelWeb.Telemetry,
      EAnyPanel.Repo,
      EAnyPanel.Vault,
      {DNSCluster, query: Application.get_env(:e_any_panel, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: EAnyPanel.PubSub},
      EAnyPanelWeb.Presence,
      {Finch, name: Finch},
      EAnyPanel.Reminders.Scheduler,
      EAnyPanel.Prices.Scheduler,
      EAnyPanel.Capabilities.Scheduler,
      EAnyPanel.Sources.Scheduler,
      EAnyPanelWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: EAnyPanel.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    EAnyPanelWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
