defmodule EAnyPanel.Accounts.GuestNames do
  @moduledoc """
  Warm, deterministic guest display names.

  Names are adjective + noun pairs. Turkish locale uses Turkish pairs;
  other locales use English pairs that stay readable everywhere.
  """

  @tr_adjectives ~w(
    Sakin Mavi Sıcak Yumuşak Altın Gümüş Ilık Nazik Dingin Açık
    Taze Parlak Sessiz Umutlu Neşeli Tatlı Serin Berrak Işıltılı Huzurlu
  )

  @tr_nouns ~w(
    Bulut Rüzgar Kahve Gezgin Yıldız Deniz Orman Işık Yağmur Çınar
    Papatya Meltem Vadi Liman Şafak Nehir Çayır Fener Yaprak Martı
  )

  @en_adjectives [
    "Calm",
    "Blue",
    "Warm",
    "Soft",
    "Golden",
    "Silver",
    "Kind",
    "Quiet",
    "Bright",
    "Fresh",
    "Gentle",
    "Clear",
    "Happy",
    "Sweet",
    "Cool",
    "Sunny",
    "Brave",
    "Merry",
    "Noble",
    "Peaceful"
  ]

  @en_nouns [
    "Cloud",
    "Breeze",
    "Coffee",
    "Wanderer",
    "Star",
    "Harbor",
    "Meadow",
    "Lantern",
    "River",
    "Willow",
    "Pine",
    "Dawn",
    "Leaf",
    "Tide",
    "Ember",
    "Garden",
    "Sparrow",
    "Horizon",
    "Pebble",
    "Maple"
  ]

  @robotic_pattern ~r/\A(?:guest[\s_\-]*[a-z0-9]{3,}|guest\s*\d+|anonymous|anon[\s_\-]*\d*)\z/i

  @doc "Build a friendly name from any seed string."
  def generate(seed, locale \\ "tr")

  def generate(seed, locale) when is_binary(seed) do
    locale = normalize_locale(locale)
    {adjectives, nouns} = lists_for(locale)
    hash = :erlang.phash2({seed, locale, "notingen-guest-name"})
    adj = Enum.at(adjectives, rem(hash, length(adjectives)))
    noun = Enum.at(nouns, rem(div(hash, length(adjectives)), length(nouns)))
    "#{adj} #{noun}"
  end

  def generate(_, locale), do: generate("guest", locale)

  @doc "Friendly name for a guest approval token."
  def for_token(token, locale \\ "tr") when is_binary(token) do
    generate("token:" <> token, locale)
  end

  @doc "Friendly name for a persisted guest user."
  def for_user(user, locale \\ "tr")

  def for_user(%{id: id, email: email}, locale) do
    generate("user:#{id}:#{email}", locale)
  end

  def for_user(_, locale), do: generate("guest", locale)

  @doc "True when a label looks like a raw guest id rather than a person's name."
  def robotic?(nil), do: true
  def robotic?(""), do: true

  def robotic?(name) when is_binary(name) do
    trimmed = String.trim(name)

    trimmed == "" or Regex.match?(@robotic_pattern, trimmed) or
      String.contains?(trimmed, "@guest.")
  end

  def robotic?(_), do: true

  @doc "Pick a usable signer name, falling back to a friendly guest name."
  def signer_name(custom, token, locale \\ "tr") do
    custom = custom |> to_string() |> String.trim()

    cond do
      custom != "" and not robotic?(custom) -> String.slice(custom, 0, 120)
      is_binary(token) and token != "" -> for_token(token, locale)
      true -> generate("guest-signer", locale)
    end
  end

  defp lists_for("tr"), do: {@tr_adjectives, @tr_nouns}
  defp lists_for(_), do: {@en_adjectives, @en_nouns}

  defp normalize_locale(locale) when is_binary(locale) do
    locale
    |> String.trim()
    |> String.downcase()
    |> String.split("-")
    |> List.first()
    |> case do
      "tr" -> "tr"
      _ -> "en"
    end
  end

  defp normalize_locale(_), do: "en"
end
