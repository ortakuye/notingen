defmodule EAnyPanelWeb.LocaleHook do
  @moduledoc "Apply session locale in LiveView mounts."
  import Phoenix.Component, only: [assign: 3]

  alias EAnyPanelWeb.Gettext, as: G

  def on_mount(:default, _params, session, socket) do
    locale =
      session
      |> Map.get("locale")
      |> G.normalize_locale()

    Gettext.put_locale(G, locale)
    {:cont, assign(socket, :locale, locale)}
  end
end
