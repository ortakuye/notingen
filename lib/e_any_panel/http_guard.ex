defmodule EAnyPanel.HttpGuard do
  @moduledoc """
  Rejects URLs the panel must not fetch: non-HTTP schemes, loopback,
  link-local, private ranges and cloud metadata hosts.
  DNS resolution is on outside the test environment so a public hostname
  that points at an internal address is refused at fetch time.
  """

  @blocked_hosts ~w(localhost localhost.localdomain metadata.google.internal metadata.internal)

  def validate_url(url) when is_binary(url) do
    uri = URI.parse(String.trim(url))

    with :ok <- scheme(uri),
         host when is_binary(host) and host != "" <- uri.host,
         :ok <- blocked_host?(host),
         :ok <- blocked_ip?(host) do
      {:ok, URI.to_string(%{uri | fragment: nil})}
    else
      _ -> {:error, :blocked_url}
    end
  end

  def validate_url(_), do: {:error, :blocked_url}

  def prepare(url) do
    with {:ok, safe} <- validate_url(url),
         :ok <- maybe_resolve(safe) do
      {:ok, safe}
    end
  end

  defp scheme(%URI{scheme: scheme}) when scheme in ["http", "https"], do: :ok
  defp scheme(_), do: :error

  defp blocked_host?(host) do
    down = String.downcase(host)

    cond do
      down in @blocked_hosts -> :error
      String.ends_with?(down, ".local") -> :error
      String.ends_with?(down, ".internal") -> :error
      String.ends_with?(down, ".localhost") -> :error
      true -> :ok
    end
  end

  defp blocked_ip?(host) do
    case :inet.parse_address(String.to_charlist(host)) do
      {:ok, ip} -> if private?(ip), do: :error, else: :ok
      _ -> :ok
    end
  end

  defp maybe_resolve(url) do
    if resolve_dns?() do
      host = URI.parse(url).host

      case :inet.parse_address(String.to_charlist(host)) do
        {:ok, _} -> :ok
        _ -> if public_dns?(host), do: :ok, else: {:error, :blocked_url}
      end
    else
      :ok
    end
  end

  defp public_dns?(host) do
    charlist = String.to_charlist(host)

    ips =
      addrs(charlist, :inet) ++ addrs(charlist, :inet6)

    ips != [] and Enum.all?(ips, &(not private?(&1)))
  end

  defp addrs(host, family) do
    case :inet.getaddrs(host, family) do
      {:ok, ips} -> ips
      _ -> []
    end
  end

  defp resolve_dns? do
    Application.get_env(:e_any_panel, :http_guard_resolve_dns, true)
  end

  defp private?({127, _, _, _}), do: true
  defp private?({10, _, _, _}), do: true
  defp private?({0, _, _, _}), do: true
  defp private?({192, 168, _, _}), do: true
  defp private?({169, 254, _, _}), do: true
  defp private?({172, second, _, _}) when second >= 16 and second <= 31, do: true
  defp private?({100, second, _, _}) when second >= 64 and second <= 127, do: true
  defp private?({0, 0, 0, 0, 0, 0, 0, 0}), do: true
  defp private?({0, 0, 0, 0, 0, 0, 0, 1}), do: true
  defp private?({0xFE80, _, _, _, _, _, _, _}), do: true
  defp private?({first, _, _, _, _, _, _, _}) when first >= 0xFC00 and first <= 0xFDFF, do: true
  defp private?(_), do: false
end
