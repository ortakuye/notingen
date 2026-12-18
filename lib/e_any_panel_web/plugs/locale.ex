defmodule EAnyPanelWeb.Plugs.Locale do
  @moduledoc "Resolve locale from query/session/Accept-Language; default English."
  import Plug.Conn

  alias EAnyPanelWeb.Gettext, as: G

  def init(opts), do: opts

  def call(conn, _opts) do
    locale =
      conn
      |> locale_from_params()
      |> then(fn
        nil -> get_session(conn, :locale)
        locale -> locale
      end)
      |> then(fn
        nil -> locale_from_header(conn)
        locale -> locale
      end)
      |> G.normalize_locale()

    Gettext.put_locale(G, locale)

    conn
    |> put_session(:locale, locale)
    |> assign(:locale, locale)
  end

  defp locale_from_params(conn) do
    case conn.params do
      %{"lang" => lang} -> G.normalize_locale(lang)
      %{"locale" => lang} -> G.normalize_locale(lang)
      _ -> nil
    end
  end

  defp locale_from_header(conn) do
    conn
    |> get_req_header("accept-language")
    |> List.first()
    |> case do
      nil ->
        nil

      header ->
        header
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(fn part -> part |> String.split(";") |> List.first() end)
        |> Enum.find_value(fn tag ->
          loc = G.normalize_locale(tag)
          if loc in G.known_locales(), do: loc
        end)
    end
  end
end
