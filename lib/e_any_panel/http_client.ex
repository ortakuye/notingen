defmodule EAnyPanel.HttpClient do
  @moduledoc """
  Public HTTP GET used by link previews and the price checker.
  Redirects are followed manually so each hop is checked by `HttpGuard`.
  """

  @max_bytes 400_000
  @max_hops 3

  def get_public(url) do
    with {:ok, safe} <- EAnyPanel.HttpGuard.prepare(url) do
      follow(safe, 0)
    end
  end

  defp follow(_url, hops) when hops > @max_hops, do: {:error, :too_many_redirects}

  defp follow(url, hops) do
    case request(url) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, clip(body)}

      {:ok, %{status: status} = resp} when status in [301, 302, 303, 307, 308] ->
        case location(resp) do
          nil ->
            {:error, :fetch_failed}

          loc ->
            next = url |> URI.merge(loc) |> URI.to_string()

            case EAnyPanel.HttpGuard.prepare(next) do
              {:ok, safe} -> follow(safe, hops + 1)
              error -> error
            end
        end

      {:ok, _} ->
        {:error, :fetch_failed}

      {:error, _} ->
        {:error, :fetch_failed}
    end
  rescue
    _ -> {:error, :fetch_failed}
  end

  defp request(url) do
    # Req rejects :connect_options when a Finch pool is set. The pool owns
    # the connection timeout; receive_timeout still bounds the response.
    Req.get(url,
      finch: [name: Finch],
      redirect: false,
      retry: false,
      decode_body: false,
      receive_timeout: 8_000,
      headers: [{"user-agent", "e-any-panel/notingen"}]
    )
  end

  defp location(resp) do
    case Req.Response.get_header(resp, "location") do
      [value | _] -> String.trim(value)
      _ -> nil
    end
  end

  defp clip(body) do
    body =
      body
      |> IO.iodata_to_binary()
      |> then(fn bin ->
        if byte_size(bin) > @max_bytes, do: binary_part(bin, 0, @max_bytes), else: bin
      end)

    case :unicode.characters_to_binary(body) do
      bin when is_binary(bin) -> bin
      {:error, good, _} -> good
      {:incomplete, good, _} -> good
    end
  end
end
