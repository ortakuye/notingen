defmodule EAnyPanel.Node.Probe do
  @moduledoc """
  Checks a remote node's public `/api/node/info`.

  Company laptops and LAN hosts are allowed. Cloud metadata addresses
  and URLs with credentials are refused. No cookies or tokens are sent.
  """

  @timeout 5_000

  def check(base_url) do
    fun = Application.get_env(:e_any_panel, :node_probe_fun)

    if is_function(fun, 1) do
      fun.(base_url)
    else
      do_check(base_url)
    end
  end

  defp do_check(base_url) do
    with {:ok, base} <- EAnyPanel.Node.normalize_base_url(base_url) do
      url = base <> "/api/node/info"

      case Req.get(url,
             finch: [name: Finch],
             redirect: false,
             retry: false,
             receive_timeout: @timeout,
             decode_body: true,
             headers: [{"accept", "application/json"}, {"user-agent", "notingen-node-probe"}]
           ) do
        {:ok, %{status: 200, body: body}} ->
          parse_body(body)

        {:ok, %{status: status}} ->
          {:error, {:http, status}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  rescue
    _ -> {:error, :probe_failed}
  end

  defp parse_body(body) when is_map(body) do
    name = body["node_name"] || body[:node_name]
    mode = body["deployment_mode"] || body[:deployment_mode]
    modules = body["enabled_modules"] || body[:enabled_modules] || []

    if is_binary(name) and name != "" do
      {:ok,
       %{
         node_name: name,
         deployment_mode: mode,
         enabled_modules: List.wrap(modules)
       }}
    else
      {:error, :bad_payload}
    end
  end

  defp parse_body(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, map} -> parse_body(map)
      _ -> {:error, :bad_payload}
    end
  end

  defp parse_body(_), do: {:error, :bad_payload}
end
