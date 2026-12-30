defmodule EAnyPanel.Blog.Handle do
  @moduledoc """
  Public blog handles. Normalised to ASCII, unique, and blocked when they
  would shadow a route, an infrastructure name, or a held claim.
  """

  @format ~r/^[a-z0-9](?:[a-z0-9-]{0,46}[a-z0-9])?$/

  @reserved ~w(
    www app api admin panel login logout session static assets mail ftp blog
    support help status docs mcp live phoenix health healthz u p g c register
    giris kayit notingen vault auth oauth users locale session sessions
    robots.txt favicon.ico manifest.webmanifest sw.js images fonts dev
    dashboard passwords bookmarks documents prices reminders lists shopping
    feed messages match approvals profile links skills download apk windows
    rss media m report export well-known autoconfig autodiscover smtp imap
    pop webmail email ns ns1 ns2 mx cdn static-assets origin staging preview
    test demo about contact privacy terms security abuse noreply no-reply
    hostmaster postmaster webmaster root ssl tls vpn git ssh
  )

  def reserved, do: @reserved ++ held()

  def held do
    :e_any_panel
    |> Application.get_env(:blog_held_handles, [])
    |> List.wrap()
    |> Enum.map(&normalize/1)
    |> Enum.reject(&(&1 == ""))
  end

  def held?(handle), do: normalize(handle) in held()

  def normalize(nil), do: ""

  def normalize(value) do
    value
    |> to_string()
    |> String.trim()
    |> String.downcase()
    |> String.replace("ğ", "g")
    |> String.replace("ü", "u")
    |> String.replace("ş", "s")
    |> String.replace("ı", "i")
    |> String.replace("i̇", "i")
    |> String.replace("ö", "o")
    |> String.replace("ç", "c")
    |> String.replace("â", "a")
    |> String.replace("î", "i")
    |> String.replace("û", "u")
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
    |> String.slice(0, 48)
  end

  def valid?(handle) when is_binary(handle) do
    String.match?(handle, @format) and String.length(handle) >= 2 and handle not in reserved()
  end

  def valid?(_), do: false

  def validate(raw) do
    handle = normalize(raw)

    cond do
      handle == "" or String.length(handle) < 2 -> {:error, :invalid_handle}
      not String.match?(handle, @format) -> {:error, :invalid_handle}
      handle in reserved() -> {:error, :reserved_handle}
      true -> {:ok, handle}
    end
  end
end
