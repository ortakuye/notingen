defmodule EAnyPanel.Domains.Probe do
  @moduledoc """
  Read-only public checks for a domain name.
  Rejects private targets. Never writes DNS. Never returns secrets.
  """

  @rdap "https://rdap.org/domain/"

  def hostname?(name) when is_binary(name) do
    String.match?(
      name,
      ~r/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/
    )
  end

  def hostname?(_), do: false

  def public_target?(name) do
    hostname?(name) and public_ips?(name)
  end

  def dns(name, extra_hosts \\ []) do
    hosts = ["@", "www" | extra_hosts] |> Enum.map(&normalize_host/1) |> Enum.uniq()

    records =
      Enum.flat_map(hosts, fn host ->
        fqdn = fqdn(name, host)
        lookup_host(fqdn, host)
      end)

    {:ok, records}
  end

  def ssl(name) do
    if public_target?(name) do
      do_ssl(name)
    else
      {:error, :blocked}
    end
  end

  def rdap(name) do
    url = @rdap <> name

    with true <- hostname?(name),
         {:ok, body} <- EAnyPanel.HttpClient.get_public(url),
         {:ok, json} <- Jason.decode(body) do
      {:ok, parse_rdap(json)}
    else
      false -> {:error, :blocked}
      {:error, _} = err -> err
      _ -> {:error, :rdap_failed}
    end
  end

  def parse_rdap(json) when is_map(json) do
    events = json["events"] || []

    expires =
      events
      |> Enum.find_value(fn
        %{"eventAction" => action, "eventDate" => date}
        when action in ["expiration", "registrar expiration"] ->
          parse_date(date)

        _ ->
          nil
      end)

    registrar =
      json
      |> Map.get("entities", [])
      |> Enum.find_value(fn entity ->
        roles = entity["roles"] || []

        if "registrar" in roles do
          get_in(entity, ["vcardArray", Access.at(1)])
          |> List.wrap()
          |> Enum.find_value(fn
            ["fn", _, _, value] -> value
            _ -> nil
          end)
        end
      end)

    %{
      expires_on: expires,
      registrar: registrar,
      status: json["status"] || []
    }
  end

  def https_head(name) do
    url = "https://#{name}/"

    case EAnyPanel.HttpGuard.prepare(url) do
      {:ok, safe} ->
        case Req.get(safe,
               finch: [name: Finch],
               redirect: false,
               retry: false,
               receive_timeout: 6_000
             ) do
          {:ok, %{status: status}} -> {:ok, status in 200..399}
          _ -> {:ok, false}
        end

      _ ->
        {:error, :blocked}
    end
  end

  def http_redirect?(name) do
    url = "http://#{name}/"

    case EAnyPanel.HttpGuard.prepare(url) do
      {:ok, safe} ->
        case Req.get(safe,
               finch: [name: Finch],
               redirect: false,
               retry: false,
               receive_timeout: 6_000
             ) do
          {:ok, %{status: status} = resp} when status in [301, 302, 307, 308] ->
            loc = resp |> Req.Response.get_header("location") |> List.first() |> to_string()
            {:ok, String.starts_with?(String.downcase(loc), "https://")}

          _ ->
            {:ok, false}
        end

      _ ->
        {:error, :blocked}
    end
  end

  defp do_ssl(name) do
    host = String.to_charlist(name)

    opts = [
      :binary,
      active: false,
      verify: :verify_none,
      server_name_indication: host,
      customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
    ]

    case :ssl.connect(host, 443, opts, 5_000) do
      {:ok, socket} ->
        result =
          case :ssl.peercert(socket) do
            {:ok, der} -> {:ok, cert_info(der)}
            _ -> {:error, :no_cert}
          end

        :ssl.close(socket)
        result

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp cert_info(der) do
    cert = :public_key.pkix_decode_cert(der, :otp)
    tbs = elem(cert, 1)
    validity = elem(tbs, 5)
    issuer = elem(tbs, 4)

    %{
      issuer: issuer_name(issuer),
      expires_on: asn1_date(elem(validity, 2))
    }
  end

  defp issuer_name(issuer) do
    issuer
    |> inspect()
    |> String.slice(0, 180)
  end

  defp asn1_date({:utcTime, value}), do: asn1_to_date(value)
  defp asn1_date({:generalTime, value}), do: asn1_to_date(value)
  defp asn1_date(_), do: nil

  defp asn1_to_date(value) do
    value = to_string(value)

    with <<y::binary-size(2), m::binary-size(2), d::binary-size(2), _::binary>> <- value,
         {year, _} <- Integer.parse(y),
         {month, _} <- Integer.parse(m),
         {day, _} <- Integer.parse(d) do
      year = if year >= 50, do: 1900 + year, else: 2000 + year
      Date.new(year, month, day) |> ok_date()
    else
      _ ->
        case value do
          <<y::binary-size(4), m::binary-size(2), d::binary-size(2), _::binary>> ->
            with {year, _} <- Integer.parse(y),
                 {month, _} <- Integer.parse(m),
                 {day, _} <- Integer.parse(d) do
              Date.new(year, month, day) |> ok_date()
            else
              _ -> nil
            end

          _ ->
            nil
        end
    end
  end

  defp ok_date({:ok, date}), do: date
  defp ok_date(_), do: nil

  defp lookup_host(fqdn, host) do
    types = [
      {~c"A", :a},
      {~c"AAAA", :aaaa},
      {~c"CNAME", :cname},
      {~c"MX", :mx},
      {~c"NS", :ns},
      {~c"TXT", :txt}
    ]

    Enum.flat_map(types, fn {type_char, type} ->
      fqdn
      |> String.to_charlist()
      |> :inet_res.lookup(:in, type, [], 3_000)
      |> Enum.map(&format_record(host, type_char, &1))
    end)
  rescue
    _ -> []
  end

  defp format_record(host, ~c"MX", {prio, value}) do
    %{name: host, rtype: "MX", value: to_string(value), priority: prio, source: "public"}
  end

  defp format_record(host, type, value) when is_tuple(value) do
    %{
      name: host,
      rtype: type |> to_string() |> String.upcase(),
      value: value |> :inet.ntoa() |> to_string(),
      priority: nil,
      source: "public"
    }
  end

  defp format_record(host, type, value) do
    text =
      cond do
        is_list(value) and value != [] and is_list(hd(List.wrap(value))) ->
          value |> List.flatten() |> Enum.map(&to_string/1) |> Enum.join("")

        is_list(value) ->
          to_string(value)

        true ->
          to_string(value)
      end

    %{
      name: host,
      rtype: type |> to_string() |> String.upcase(),
      value: text,
      priority: nil,
      source: "public"
    }
  end

  defp fqdn(domain, "@"), do: domain
  defp fqdn(domain, host), do: host <> "." <> domain

  defp normalize_host(nil), do: "@"

  defp normalize_host(host) do
    host = host |> to_string() |> String.trim() |> String.downcase()
    if host in ["", "@", "*"], do: "@", else: host
  end

  defp public_ips?(name) do
    charlist = String.to_charlist(name)
    ips = addrs(charlist, :inet) ++ addrs(charlist, :inet6)
    ips != [] and Enum.all?(ips, &public_ip?/1)
  end

  defp addrs(host, family) do
    case :inet.getaddrs(host, family) do
      {:ok, ips} -> ips
      _ -> []
    end
  end

  defp public_ip?({127, _, _, _}), do: false
  defp public_ip?({10, _, _, _}), do: false
  defp public_ip?({0, _, _, _}), do: false
  defp public_ip?({192, 168, _, _}), do: false
  defp public_ip?({169, 254, _, _}), do: false
  defp public_ip?({172, second, _, _}) when second >= 16 and second <= 31, do: false
  defp public_ip?({100, second, _, _}) when second >= 64 and second <= 127, do: false
  defp public_ip?(_), do: true

  defp parse_date(nil), do: nil

  defp parse_date(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, dt, _} ->
        DateTime.to_date(dt)

      _ ->
        case Date.from_iso8601(String.slice(value, 0, 10)) do
          {:ok, date} -> date
          _ -> nil
        end
    end
  end

  defp parse_date(_), do: nil
end
