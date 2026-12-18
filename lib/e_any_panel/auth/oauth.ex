defmodule EAnyPanel.Auth.OAuth do
  @moduledoc """
  Assent-backed OAuth providers for sign-in.

  Enabled providers need `*_CLIENT_ID` and `*_CLIENT_SECRET` env vars.
  ChatGPT / Claude / Grok have no public consumer IdP — listed as coming soon.
  """

  @providers %{
    "google" => Assent.Strategy.Google,
    "github" => Assent.Strategy.Github,
    "microsoft" => Assent.Strategy.AzureAD
  }

  @coming_soon ~w(chatgpt claude grok)

  def providers, do: Map.keys(@providers) |> Enum.sort()

  def coming_soon_providers, do: @coming_soon

  def provider?(name) when is_binary(name), do: Map.has_key?(@providers, name)
  def provider?(_), do: false

  def strategy(name) when is_binary(name), do: Map.fetch!(@providers, name)

  def enabled_providers do
    Enum.filter(providers(), &configured?/1)
  end

  def configured?(provider) when is_binary(provider) do
    case config(provider) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  def authorize_url(provider) do
    with {:ok, config} <- config(provider),
         strategy <- strategy(provider) do
      strategy.authorize_url(config)
    end
  end

  def callback(provider, params, session_params) do
    with {:ok, config} <- config(provider),
         strategy <- strategy(provider) do
      config
      |> Keyword.put(:session_params, session_params)
      |> strategy.callback(params)
    end
  end

  def config(provider) when is_binary(provider) do
    if not provider?(provider) do
      {:error, :unknown_provider}
    else
      env_prefix = env_prefix(provider)
      client_id = System.get_env("#{env_prefix}_CLIENT_ID")
      client_secret = System.get_env("#{env_prefix}_CLIENT_SECRET")

      cond do
        is_nil(client_id) or client_id == "" or is_nil(client_secret) or client_secret == "" ->
          {:error, :not_configured}

        true ->
          base = [
            client_id: client_id,
            client_secret: client_secret,
            redirect_uri: redirect_uri(provider),
            http_adapter: {Assent.HTTPAdapter.Req, []}
          ]

          {:ok, maybe_provider_opts(provider, base)}
      end
    end
  end

  defp env_prefix("google"), do: "GOOGLE"
  defp env_prefix("github"), do: "GITHUB"
  defp env_prefix("microsoft"), do: "MICROSOFT"
  defp env_prefix(_), do: "OAUTH"

  defp maybe_provider_opts("microsoft", config) do
    tenant =
      System.get_env("MICROSOFT_TENANT_ID") || System.get_env("MICROSOFT_GRAPH_TENANT") ||
        "common"

    config
    |> Keyword.put(:tenant_id, tenant)
    # Prefer query callback so Plug CSRF stays happy (Azure defaults to form_post).
    |> Keyword.put(:authorization_params, scope: "email profile openid", response_mode: "query")
  end

  defp maybe_provider_opts(_provider, config), do: config

  defp redirect_uri(provider) do
    base =
      System.get_env("OAUTH_REDIRECT_BASE") ||
        System.get_env("PHX_HOST")
        |> case do
          nil -> "http://localhost:4000"
          host -> "https://#{host}"
        end
        |> String.trim_trailing("/")

    "#{base}/auth/#{provider}/callback"
  end

  def label("google"), do: "Google"
  def label("github"), do: "GitHub"
  def label("microsoft"), do: "Microsoft"
  def label("chatgpt"), do: "ChatGPT"
  def label("claude"), do: "Claude"
  def label("grok"), do: "Grok"
  def label(other), do: other
end
