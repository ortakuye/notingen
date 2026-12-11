defmodule EAnyPanel.Prices.Extractor do
  @moduledoc """
  Pluggable price extraction. `:auto` tries JSON-LD, then Open Graph, then meta.
  Pass `:json_ld`, `:open_graph` or `:meta` to force one strategy.
  """

  def extract(html, which \\ :auto) when is_binary(html) do
    result =
      case which do
        :json_ld -> json_ld(html)
        :open_graph -> open_graph(html)
        :meta -> meta_price(html)
        _ -> json_ld(html) || open_graph(html) || meta_price(html)
      end

    result || :error
  end

  def parse_amount(nil), do: :error
  def parse_amount(number) when is_integer(number), do: {:ok, Decimal.new(number)}

  def parse_amount(number) when is_float(number) do
    {:ok, number |> :erlang.float_to_binary(decimals: 4) |> Decimal.new()}
  end

  def parse_amount(value) when is_binary(value) do
    cleaned = value |> String.trim() |> String.replace(~r/[^\d,.\-]/u, "")

    if cleaned in ["", "-", ".", ","] do
      :error
    else
      case Decimal.parse(normalize_number(cleaned)) do
        {decimal, ""} -> {:ok, decimal}
        _ -> :error
      end
    end
  end

  def parse_amount(_), do: :error

  defp json_ld(html) do
    ~r/<script[^>]*type=["']application\/ld\+json["'][^>]*>(.*?)<\/script>/is
    |> Regex.scan(html)
    |> Enum.find_value(fn [_, json] ->
      case Jason.decode(String.trim(json)) do
        {:ok, data} ->
          case walk(data) do
            {:ok, amount, currency} ->
              {:ok, %{amount: amount, currency: blank_to_nil(currency), source: "json-ld"}}

            _ ->
              nil
          end

        _ ->
          nil
      end
    end)
  end

  defp walk(list) when is_list(list), do: Enum.find_value(list, &walk/1)

  defp walk(%{"@graph" => graph}) when is_list(graph), do: walk(graph)

  defp walk(map) when is_map(map) do
    cond do
      match_type?(map, "Product") ->
        case price_from(map["offers"] || map) do
          {:ok, amount, currency} -> {:ok, amount, currency}
          _ -> nil
        end

      match_type?(map, "Offer") ->
        case price_from(map) do
          {:ok, amount, currency} -> {:ok, amount, currency}
          _ -> nil
        end

      true ->
        nil
    end
  end

  defp walk(_), do: nil

  defp price_from(nil), do: :error
  defp price_from(offers) when is_list(offers), do: Enum.find_value(offers, :error, &price_from/1)

  defp price_from(offer) when is_map(offer) do
    raw = offer["price"] || offer["lowPrice"] || get_in(offer, ["priceSpecification", "price"])

    currency =
      offer["priceCurrency"] || get_in(offer, ["priceSpecification", "priceCurrency"])

    case parse_amount(raw) do
      {:ok, amount} -> {:ok, amount, currency}
      :error -> :error
    end
  end

  defp price_from(_), do: :error

  defp match_type?(map, type) when is_map(map) do
    case map["@type"] do
      ^type -> true
      types when is_list(types) -> type in types
      _ -> false
    end
  end

  defp match_type?(_, _), do: false

  defp open_graph(html) do
    amount = meta_property(html, "product:price:amount") || meta_property(html, "og:price:amount")

    currency =
      meta_property(html, "product:price:currency") || meta_property(html, "og:price:currency")

    case parse_amount(amount) do
      {:ok, decimal} ->
        {:ok, %{amount: decimal, currency: blank_to_nil(currency), source: "open-graph"}}

      _ ->
        nil
    end
  end

  defp meta_price(html) do
    amount = itemprop(html, "price")
    currency = itemprop(html, "priceCurrency")

    case parse_amount(amount) do
      {:ok, decimal} ->
        {:ok, %{amount: decimal, currency: blank_to_nil(currency), source: "meta"}}

      _ ->
        nil
    end
  end

  defp meta_property(html, property) do
    escaped = Regex.escape(property)

    [
      ~r/<meta[^>]+property=["']#{escaped}["'][^>]+content=["']([^"']+)["']/i,
      ~r/<meta[^>]+content=["']([^"']+)["'][^>]+property=["']#{escaped}["']/i
    ]
    |> Enum.find_value(fn pattern ->
      case Regex.run(pattern, html) do
        [_, value] -> String.trim(value)
        _ -> nil
      end
    end)
  end

  defp itemprop(html, name) do
    escaped = Regex.escape(name)

    [
      ~r/<meta[^>]+itemprop=["']#{escaped}["'][^>]+content=["']([^"']+)["']/i,
      ~r/<meta[^>]+content=["']([^"']+)["'][^>]+itemprop=["']#{escaped}["']/i,
      ~r/<[^>]+itemprop=["']#{escaped}["'][^>]*>([^<]+)</i
    ]
    |> Enum.find_value(fn pattern ->
      case Regex.run(pattern, html) do
        [_, value] -> String.trim(value)
        _ -> nil
      end
    end)
  end

  defp normalize_number(value) do
    cond do
      String.contains?(value, ",") and String.contains?(value, ".") ->
        if last_index(value, ",") > last_index(value, ".") do
          value |> String.replace(".", "") |> String.replace(",", ".")
        else
          String.replace(value, ",", "")
        end

      String.contains?(value, ",") ->
        case String.split(value, ",") do
          [head, fraction] when byte_size(fraction) <= 2 -> head <> "." <> fraction
          parts -> Enum.join(parts, "")
        end

      true ->
        value
    end
  end

  defp last_index(value, grapheme) do
    value
    |> String.graphemes()
    |> Enum.with_index()
    |> Enum.filter(fn {char, _} -> char == grapheme end)
    |> List.last()
    |> case do
      {_, index} -> index
      _ -> -1
    end
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value), do: value |> to_string() |> String.trim() |> String.upcase()
end
