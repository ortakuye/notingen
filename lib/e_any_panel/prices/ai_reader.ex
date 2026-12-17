defmodule EAnyPanel.Prices.AiReader do
  @moduledoc """
  Reads a product price from page text when structured markup is missing.

  Uses official API keys only: `XAI_API_KEY` for Grok and `OPENAI_API_KEY`
  for OpenAI. ChatGPT and Grok chat memberships are not server credentials
  and are not accepted.
  """

  alias EAnyPanel.Prices.Extractor

  @text_limit 12_000

  def configured? do
    providers() != []
  end

  def providers do
    preferred = System.get_env("PRICE_AI_PROVIDER") || "auto"

    available =
      Enum.filter(
        [
          key_present?("XAI_API_KEY") && :grok,
          key_present?("OPENAI_API_KEY") && :openai
        ],
        & &1
      )

    case preferred do
      "grok" -> Enum.filter(available, &(&1 == :grok))
      "openai" -> Enum.filter(available, &(&1 == :openai))
      _ -> available
    end
  end

  def read(html) when is_binary(html) do
    case Application.get_env(:e_any_panel, :price_ai_fun) do
      fun when is_function(fun, 1) ->
        normalize(fun.(html), "ai")

      _ ->
        read_with_providers(html, providers())
    end
  end

  def read(_), do: :error

  defp read_with_providers(_html, []), do: :error

  defp read_with_providers(html, [provider | rest]) do
    case call(provider, page_text(html)) do
      {:ok, extracted} -> {:ok, extracted}
      _ -> read_with_providers(html, rest)
    end
  end

  defp call(provider, text) do
    {url, key, model, source} = endpoint(provider)

    body = %{
      model: model,
      temperature: 0,
      messages: [
        %{
          role: "system",
          content:
            "Extract the current selling price of the main product. Reply with JSON only: {\"amount\":\"12.50\",\"currency\":\"TRY\",\"title\":\"name\"}. If there is no price, reply {\"amount\":null}."
        },
        %{role: "user", content: text}
      ]
    }

    case Req.post(url,
           finch: [name: Finch],
           json: body,
           auth: {:bearer, key},
           receive_timeout: 20_000,
           retry: false
         ) do
      {:ok, %{status: status, body: response}} when status in 200..299 ->
        content = get_in(response, ["choices", Access.at(0), "message", "content"])
        normalize(parse_content(content), source)

      _ ->
        :error
    end
  rescue
    _ -> :error
  end

  defp endpoint(:grok) do
    {"https://api.x.ai/v1/chat/completions", System.get_env("XAI_API_KEY"),
     System.get_env("PRICE_GROK_MODEL") || "grok-3-mini", "grok"}
  end

  defp endpoint(:openai) do
    {"https://api.openai.com/v1/chat/completions", System.get_env("OPENAI_API_KEY"),
     System.get_env("PRICE_OPENAI_MODEL") || "gpt-4o-mini", "openai"}
  end

  defp parse_content(content) when is_binary(content) do
    json =
      case Regex.run(~r/\{.*\}/s, content) do
        [match] -> match
        _ -> content
      end

    case Jason.decode(json) do
      {:ok, map} when is_map(map) -> map
      _ -> nil
    end
  end

  defp parse_content(_), do: nil

  defp normalize(%{"amount" => amount} = map, source) when not is_nil(amount) do
    case Extractor.parse_amount(amount) do
      {:ok, decimal} ->
        if Decimal.compare(decimal, 0) == :gt do
          {:ok,
           %{
             amount: decimal,
             currency: currency(map["currency"]),
             title: title(map["title"]),
             source: source
           }}
        else
          :error
        end

      :error ->
        :error
    end
  end

  defp normalize(%{amount: amount} = map, source) when not is_nil(amount) do
    normalize(
      %{"amount" => amount, "currency" => map[:currency], "title" => map[:title]},
      source
    )
  end

  defp normalize({:ok, map}, source) when is_map(map), do: normalize(map, source)
  defp normalize(_, _), do: :error

  defp currency(value) when is_binary(value) do
    trimmed = value |> String.trim() |> String.upcase()
    if trimmed == "", do: nil, else: String.slice(trimmed, 0, 8)
  end

  defp currency(_), do: nil

  defp title(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: nil, else: String.slice(trimmed, 0, 200)
  end

  defp title(_), do: nil

  def page_text(html) do
    html
    |> String.replace(~r/<script\b[^>]*>.*?<\/script>/is, " ")
    |> String.replace(~r/<style\b[^>]*>.*?<\/style>/is, " ")
    |> String.replace(~r/<[^>]+>/, " ")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.slice(0, @text_limit)
  end

  defp key_present?(name) do
    case System.get_env(name) do
      value when is_binary(value) -> String.trim(value) != ""
      _ -> false
    end
  end
end
