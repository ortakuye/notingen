defmodule EAnyPanel.Sources.Fetch do
  @moduledoc """
  Public fetches for connected sources. Every URL and redirect hop goes
  through HttpGuard. Bodies are size-limited. Tokens are never logged.
  """

  @max_bytes 800_000

  def get(url) when is_binary(url) do
    case Application.get_env(:e_any_panel, :sources_fetch_fun) do
      fun when is_function(fun, 1) -> fun.(url)
      _ -> EAnyPanel.HttpClient.get_public(url)
    end
  end

  def get(_), do: {:error, :invalid_url}

  def clip(body) when is_binary(body) and byte_size(body) > @max_bytes do
    binary_part(body, 0, @max_bytes)
  end

  def clip(body), do: body
end
