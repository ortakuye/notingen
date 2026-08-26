defmodule EAnyPanel.NpmClient do
  @moduledoc """
  Minimal client for the Nginx Proxy Manager (NPM) REST API.
  Reads proxy hosts so the panel can list every site behind the proxy.
  """

  require Logger

  @base_url Application.compile_env(:e_any_panel, __MODULE__, [])[:base_url] ||
              "http://core-nginx:81"
  @token Application.compile_env(:e_any_panel, __MODULE__, [])[:token] ||
           System.get_env("NPM_API_TOKEN")

  @doc "Returns a list of proxy hosts: [%{id, domain, forward, enabled}]"
  def list_proxy_hosts do
    url = "#{@base_url}/api/nginx/proxy-hosts?expand=1"

    headers = [{"Authorization", "Bearer #{@token}"}]

    case Finch.request(Finch, %{method: :get, url: url, headers: headers}) do
      {:ok, %{status: 200, body: body}} ->
        body
        |> Jason.decode!()
        |> Enum.map(fn host ->
          domains = host["domain_names"] || []

          %{
            id: host["id"],
            domain: Enum.join(domains, ", "),
            forward_host: host["forward_host"],
            forward_port: host["forward_port"],
            ssl: (host["certificate_id"] || 0) != 0,
            enabled: host["enabled"] != false,
            block_exploits: host["block_exploits"] == true
          }
        end)

      {:ok, %{status: status, body: body}} ->
        Logger.warning("NPM API returned #{status}: #{inspect(body)}")
        []

      {:error, reason} ->
        Logger.warning("NPM API request failed: #{inspect(reason)}")
        []
    end
  rescue
    _ ->
      []
  end
end
