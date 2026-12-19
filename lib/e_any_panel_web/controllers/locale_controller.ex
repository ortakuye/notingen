defmodule EAnyPanelWeb.LocaleController do
  use EAnyPanelWeb, :controller

  alias EAnyPanelWeb.Gettext, as: G

  def update(conn, %{"locale" => locale} = params) do
    locale = G.normalize_locale(locale)
    Gettext.put_locale(G, locale)

    redirect_to =
      case params["to"] do
        to when is_binary(to) ->
          if safe_local_path?(to), do: to, else: ~p"/"

        _ ->
          ~p"/"
      end

    conn
    |> put_session(:locale, locale)
    |> redirect(to: redirect_to)
  end

  defp safe_local_path?(to) do
    String.starts_with?(to, "/") and not String.starts_with?(to, "//")
  end
end
