defmodule EAnyPanel.Integrations.OneNote do
  @moduledoc """
  Microsoft Graph OneNote client for explicit, on-demand reads.

  No background sync. Tokens stay in the runtime environment; never commit them.
  Write/update paths are intentionally absent until conflict rules are approved.
  """

  @graph "https://graph.microsoft.com/v1.0"
  @scopes "Notes.Read User.Read offline_access"

  @typedoc "Bearer access token for Microsoft Graph"
  @type token :: String.t()

  @doc "True when a one-shot access token or public client id is configured."
  def configured? do
    present?(access_token()) or present?(client_id())
  end

  @doc "Start OAuth 2.0 device code flow for personal Microsoft accounts."
  def start_device_code(opts \\ []) do
    with {:ok, client_id} <- require_client_id(),
         tenant <- tenant(opts),
         {:ok, body} <-
           post_form(
             "https://login.microsoftonline.com/#{tenant}/oauth2/v2.0/devicecode",
             %{"client_id" => client_id, "scope" => scopes(opts)},
             opts
           ) do
      {:ok,
       %{
         device_code: body["device_code"],
         user_code: body["user_code"],
         verification_uri: body["verification_uri"],
         expires_in: body["expires_in"],
         interval: body["interval"] || 5,
         message: body["message"],
         tenant: tenant,
         client_id: client_id
       }}
    end
  end

  @doc "Poll until the device code is approved or fails."
  def poll_token(
        %{device_code: device_code, client_id: client_id, tenant: tenant} = session,
        opts \\ []
      ) do
    interval = max(session[:interval] || 5, 1)
    deadline = System.monotonic_time(:second) + (session[:expires_in] || 900)

    do_poll_token(device_code, client_id, tenant, interval, deadline, opts)
  end

  @doc "List OneNote notebooks for the signed-in user."
  def list_notebooks(token, opts \\ []) when is_binary(token) do
    case get_json(
           token,
           "/me/onenote/notebooks?$select=id,displayName,createdDateTime,lastModifiedDateTime,links",
           opts
         ) do
      {:ok, %{"value" => value}} when is_list(value) -> {:ok, value}
      other -> other
    end
  end

  @doc "List pages in a section."
  def list_section_pages(token, section_id, opts \\ [])
      when is_binary(token) and is_binary(section_id) do
    path =
      "/me/onenote/sections/#{URI.encode(section_id)}/pages?$select=id,title,createdDateTime,lastModifiedDateTime,contentUrl"

    case get_json(token, path, opts) do
      {:ok, %{"value" => value}} when is_list(value) -> {:ok, value}
      other -> other
    end
  end

  @doc "Fetch page HTML content. Returns {:ok, html}."
  def get_page_content(token, page_id, opts \\ [])
      when is_binary(token) and is_binary(page_id) do
    path = "/me/onenote/pages/#{URI.encode(page_id)}/content"

    case request(
           :get,
           @graph <> path,
           [auth: {:bearer, token}, headers: [{"accept", "text/html"}]],
           opts
         ) do
      {:ok, %{status: 200, body: body}} when is_binary(body) -> {:ok, body}
      {:ok, %{status: status, body: body}} -> {:error, {:http, status, summarize_body(body)}}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Strip tags to a short plain-text preview for probes and logs."
  def html_preview(html, max_len \\ 500) when is_binary(html) do
    html
    |> String.replace(~r/(?i)<script[\s\S]*?<\/script>/, " ")
    |> String.replace(~r/(?i)<style[\s\S]*?<\/style>/, " ")
    |> String.replace(~r/<[^>]+>/, " ")
    |> String.replace(~r/&nbsp;/i, " ")
    |> String.replace(~r/&amp;/i, "&")
    |> String.replace(~r/&lt;/i, "<")
    |> String.replace(~r/&gt;/i, ">")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.slice(0, max_len)
  end

  @doc "Known NOTINGEN customer daily pages from SAP/NOTINGEN-ESLEME.json (read-only probe targets)."
  def default_probe_pages do
    [
      %{
        name: "Köksan",
        section_id: "0-545AE3464369E1A8!s22dc01616efe49acbe610e66bfa32474",
        page_id:
          "0-a3dbaaadac1f4ae098cd1c8b277d47b2!81-545AE3464369E1A8!s22dc01616efe49acbe610e66bfa32474",
        title: "2026-12 | Günlük Aktivite"
      },
      %{
        name: "Gratis",
        section_id: "0-545AE3464369E1A8!s714969232ddc4e68bce5e19be7eedacf",
        page_id:
          "0-42a3d23f1d9f4bff84fd7f4c10ed4ef1!48-545AE3464369E1A8!s714969232ddc4e68bce5e19be7eedacf",
        title: "2026-12 | Günlük Aktivite"
      },
      %{
        name: "Mata",
        section_id: "0-545AE3464369E1A8!s6663908661034987b685bb1bd1b036ef",
        page_id:
          "0-2033d36f2e014cc3b6ba70516265bd82!32-545AE3464369E1A8!s6663908661034987b685bb1bd1b036ef",
        title: "2026-12 | Günlük Aktivite"
      }
    ]
  end

  @doc "Resolve a usable token from opts, env access token, or device-code session."
  def resolve_token(opts \\ []) do
    cond do
      present?(opts[:token]) ->
        {:ok, opts[:token]}

      present?(access_token()) ->
        {:ok, access_token()}

      present?(client_id()) ->
        with {:ok, session} <- start_device_code(opts),
             :ok <- emit_device_instructions(session, opts),
             {:ok, token_body} <- poll_token(session, opts) do
          {:ok, token_body["access_token"]}
        end

      true ->
        {:error, :not_configured}
    end
  end

  defp do_poll_token(device_code, client_id, tenant, interval, deadline, opts) do
    if System.monotonic_time(:second) > deadline do
      {:error, :device_code_expired}
    else
      case post_form(
             "https://login.microsoftonline.com/#{tenant}/oauth2/v2.0/token",
             %{
               "grant_type" => "urn:ietf:params:oauth:grant-type:device_code",
               "client_id" => client_id,
               "device_code" => device_code
             },
             opts
           ) do
        {:ok, %{"access_token" => _} = body} ->
          {:ok, body}

        {:error, {:http, 400, %{"error" => "authorization_pending"}}} ->
          Process.sleep(interval * 1000)
          do_poll_token(device_code, client_id, tenant, interval, deadline, opts)

        {:error, {:http, 400, %{"error" => "slow_down"}}} ->
          Process.sleep((interval + 5) * 1000)
          do_poll_token(device_code, client_id, tenant, interval, deadline, opts)

        {:error, {:http, 400, %{"error" => "expired_token"}}} ->
          {:error, :device_code_expired}

        {:error, {:http, 400, %{"error" => "authorization_declined"}}} ->
          {:error, :authorization_declined}

        other ->
          other
      end
    end
  end

  defp emit_device_instructions(session, opts) do
    sink = Keyword.get(opts, :io, &IO.puts/1)

    sink.("""
    OneNote Graph device login
    1) Open #{session.verification_uri}
    2) Enter code: #{session.user_code}
    Waiting for approval...
    """)

    :ok
  end

  defp get_json(token, path, opts) do
    case request(:get, @graph <> path, [auth: {:bearer, token}], opts) do
      {:ok, %{status: 200, body: body}} -> decode_json(body)
      {:ok, %{status: status, body: body}} -> {:error, {:http, status, summarize_body(body)}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp post_form(url, form, opts) do
    case request(:post, url, [form: form], opts) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        decode_json(body)

      {:ok, %{status: status, body: body}} ->
        case decode_json(body) do
          {:ok, map} -> {:error, {:http, status, map}}
          _ -> {:error, {:http, status, summarize_body(body)}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp decode_json(body) when is_map(body), do: {:ok, body}

  defp decode_json(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, map} when is_map(map) -> {:ok, map}
      {:ok, other} -> {:error, {:unexpected_json, other}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp decode_json(other), do: {:error, {:unexpected_body, other}}

  defp request(method, url, req_opts, opts) do
    http = Keyword.get(opts, :http, &default_http/1)

    http.(Keyword.merge([method: method, url: url, receive_timeout: 30_000], req_opts))
  end

  defp default_http(request_opts), do: Req.request(request_opts)

  defp summarize_body(body) when is_binary(body), do: String.slice(body, 0, 240)

  defp summarize_body(body) when is_map(body),
    do: Map.take(body, ["error", "error_description", "message"])

  defp summarize_body(body), do: inspect(body)

  defp require_client_id do
    case client_id() do
      id when is_binary(id) and id != "" -> {:ok, id}
      _ -> {:error, :missing_client_id}
    end
  end

  defp client_id, do: config(:client_id) || System.get_env("MICROSOFT_GRAPH_CLIENT_ID")
  defp access_token, do: config(:access_token) || System.get_env("MICROSOFT_GRAPH_ACCESS_TOKEN")

  defp tenant(opts),
    do:
      opts[:tenant] || config(:tenant) || System.get_env("MICROSOFT_GRAPH_TENANT") || "consumers"

  defp scopes(opts), do: opts[:scope] || config(:scope) || @scopes

  defp config(key) do
    Application.get_env(:e_any_panel, __MODULE__, []) |> Keyword.get(key)
  end

  defp present?(value) when is_binary(value), do: String.trim(value) != ""
  defp present?(_), do: false
end
