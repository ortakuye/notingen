defmodule EAnyPanelWeb.Gettext do
  @moduledoc """
  A module providing Internationalization with a gettext-based API.

  Default locale is English (`en`). Turkish (`tr`) and other locales are optional.
  """
  use Gettext.Backend, otp_app: :e_any_panel

  @locales ~w(en tr de fr es)

  def known_locales, do: @locales

  def default_locale, do: "en"

  def normalize_locale(nil), do: default_locale()

  def normalize_locale(locale) when is_binary(locale) do
    base =
      locale
      |> String.trim()
      |> String.downcase()
      |> String.replace("_", "-")
      |> String.split("-")
      |> List.first()

    if base in @locales, do: base, else: default_locale()
  end

  def normalize_locale(_), do: default_locale()

  def locale_label("en"), do: "English"
  def locale_label("tr"), do: "Türkçe"
  def locale_label("de"), do: "Deutsch"
  def locale_label("fr"), do: "Français"
  def locale_label("es"), do: "Español"
  def locale_label(other), do: other
end
