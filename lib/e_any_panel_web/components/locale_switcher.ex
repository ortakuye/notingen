defmodule EAnyPanelWeb.LocaleSwitcher do
  use Phoenix.Component
  use Gettext, backend: EAnyPanelWeb.Gettext
  use EAnyPanelWeb, :verified_routes

  alias EAnyPanelWeb.Gettext, as: G

  attr :locale, :string, required: true
  attr :to, :string, default: "/"
  attr :id, :string, default: "locale-switcher"
  attr :class, :any, default: nil
  attr :compact, :boolean, default: false

  def switcher(assigns) do
    assigns = assign(assigns, :locales, G.known_locales())

    ~H"""
    <div id={@id} class={@class || "inline-flex"}>
      <label class="sr-only" for={"#{@id}-select"}>{gettext("Language")}</label>
      <select
        id={"#{@id}-select"}
        name="locale"
        class="select select-bordered select-sm min-h-10"
        data-to={@to}
        onchange="window.location='/locale/'+this.value+'?to='+encodeURIComponent(window.location.pathname+window.location.search)"
      >
        <option :for={loc <- @locales} value={loc} selected={loc == @locale}>
          {if @compact, do: String.upcase(loc), else: G.locale_label(loc)}
        </option>
      </select>
    </div>
    """
  end
end
