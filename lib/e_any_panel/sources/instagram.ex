defmodule EAnyPanel.Sources.Instagram do
  @moduledoc """
  Instagram API with Instagram Login, professional accounts only.

  Official endpoints used:
  - https://www.instagram.com/oauth/authorize
  - https://api.instagram.com/oauth/access_token
  - https://graph.instagram.com/access_token
  - https://graph.instagram.com/refresh_access_token
  - https://graph.instagram.com/v27.0/me/media

  Shown only when INSTAGRAM_APP_ID and INSTAGRAM_APP_SECRET are set.
  """

  def configured? do
    id = config(:app_id)
    secret = config(:app_secret)
    is_binary(id) and id != "" and is_binary(secret) and secret != ""
  end

  def authorize_url(redirect_uri, state) do
    query =
      URI.encode_query(%{
        "client_id" => config(:app_id),
        "redirect_uri" => redirect_uri,
        "response_type" => "code",
        "scope" => "instagram_business_basic",
        "state" => state
      })

    "https://www.instagram.com/oauth/authorize?" <> query
  end

  def exchange_code(code, redirect_uri) do
    request(:post, "https://api.instagram.com/oauth/access_token", %{
      "client_id" => config(:app_id),
      "client_secret" => config(:app_secret),
      "grant_type" => "authorization_code",
      "redirect_uri" => redirect_uri,
      "code" => code
    })
  end

  def long_lived(short_token) do
    request(:get, "https://graph.instagram.com/access_token", %{
      "grant_type" => "ig_exchange_token",
      "client_secret" => config(:app_secret),
      "access_token" => short_token
    })
  end

  def refresh(token) do
    request(:get, "https://graph.instagram.com/refresh_access_token", %{
      "grant_type" => "ig_refresh_token",
      "access_token" => token
    })
  end

  def media(token) do
    request(:get, "https://graph.instagram.com/v27.0/me/media", %{
      "fields" => "id,caption,media_type,permalink,timestamp,media_url,thumbnail_url",
      "access_token" => token
    })
  end

  defp request(method, url, params) do
    case Application.get_env(:e_any_panel, :instagram_request_fun) do
      fun when is_function(fun, 3) ->
        fun.(method, url, params)

      _ ->
        do_request(method, url, params)
    end
  end

  defp do_request(:get, url, params) do
    case Req.get(url, params: params, receive_timeout: 8_000, retry: false) do
      {:ok, %{status: status, body: body}} when status in 200..299 -> {:ok, decode(body)}
      _ -> {:error, :instagram_failed}
    end
  rescue
    _ -> {:error, :instagram_failed}
  end

  defp do_request(:post, url, params) do
    case Req.post(url, form: params, receive_timeout: 8_000, retry: false) do
      {:ok, %{status: status, body: body}} when status in 200..299 -> {:ok, decode(body)}
      _ -> {:error, :instagram_failed}
    end
  rescue
    _ -> {:error, :instagram_failed}
  end

  defp decode(body) when is_map(body), do: body

  defp decode(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, map} -> map
      _ -> %{}
    end
  end

  defp decode(_), do: %{}

  defp config(key) do
    Application.get_env(:e_any_panel, __MODULE__, [])
    |> Keyword.get(key)
    |> case do
      value when is_binary(value) and value != "" -> value
      _ -> env(key)
    end
  end

  defp env(:app_id), do: System.get_env("INSTAGRAM_APP_ID")
  defp env(:app_secret), do: System.get_env("INSTAGRAM_APP_SECRET")
end
