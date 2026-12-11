defmodule EAnyPanel.Prices do
  @moduledoc """
  Tracks product URLs, stores price history and flags a drop below the
  target price or the previous price when the currency matches.
  """

  import Ecto.Query, warn: false
  alias EAnyPanel.Repo
  alias EAnyPanel.Prices.{AiReader, Extractor, Product, Snapshot}

  def list(user_id) do
    Repo.all(
      from p in Product,
        where: p.user_id == ^user_id,
        order_by: [desc: p.price_drop, asc: p.title]
    )
  end

  def get(user_id, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> Repo.get_by(Product, id: int, user_id: user_id)
      _ -> nil
    end
  end

  def get!(user_id, id) do
    get(user_id, id) || raise Ecto.NoResultsError, queryable: Product
  end

  def snapshots(product, limit \\ 20) do
    Repo.all(
      from s in Snapshot,
        where: s.tracked_product_id == ^product.id,
        order_by: [desc: s.fetched_at],
        limit: ^limit
    )
  end

  def create(user_id, attrs) do
    attrs = stringify(attrs)

    with :ok <- public_url?(attrs["url"]) do
      %Product{user_id: user_id}
      |> Product.changeset(attrs)
      |> Repo.insert()
    end
  end

  @doc """
  Adds a public product URL to the watch list and records the first price.
  A failed first read keeps the product so a later check can try again.
  """
  def watch(user_id, attrs, opts \\ []) do
    attrs = stringify(attrs)
    url = attrs["url"] |> to_string() |> String.trim()

    case find_by_url(user_id, url) do
      nil ->
        case create(user_id, attrs) do
          {:ok, product} -> refresh_or_keep(user_id, product, opts)
          other -> other
        end

      product ->
        refresh_or_keep(user_id, product, opts)
    end
  end

  def update(user_id, id, attrs) do
    case get(user_id, id) do
      nil ->
        {:error, :not_found}

      product ->
        product
        |> Product.changeset(Map.take(stringify(attrs), ["title", "target_price", "currency"]))
        |> Repo.update()
    end
  end

  def check_all(user_id) do
    results =
      user_id
      |> list()
      |> Enum.take(20)
      |> Enum.map(&refresh/1)

    %{
      checked: Enum.count(results, &match?({:ok, _}, &1)),
      failed: Enum.count(results, &match?({:error, _}, &1)),
      drops:
        Enum.count(results, fn
          {:ok, product} -> product.price_drop
          _ -> false
        end)
    }
  end

  def lowest_prices(user_id) do
    Repo.all(
      from s in Snapshot,
        join: p in Product,
        on: p.id == s.tracked_product_id,
        where: p.user_id == ^user_id,
        group_by: s.tracked_product_id,
        select: {s.tracked_product_id, min(s.amount)}
    )
    |> Map.new()
  end

  def drops(user_id) do
    Repo.all(
      from p in Product,
        where: p.user_id == ^user_id and p.price_drop == true,
        order_by: [asc: p.title]
    )
  end

  defp find_by_url(_user_id, ""), do: nil

  defp find_by_url(user_id, url) do
    Repo.get_by(Product, user_id: user_id, url: url)
  end

  defp refresh_or_keep(user_id, product, opts) do
    case refresh(product, opts) do
      {:ok, updated} -> {:ok, updated}
      {:error, _reason} -> {:ok, get!(user_id, product.id)}
    end
  end

  @doc """
  Builds a prompt the signed-in owner can send from their own Grok membership.
  The server does not hold the membership session.
  """
  def grok_prompt(user_id, id, opts \\ []) do
    case get(user_id, id) do
      nil ->
        {:error, :not_found}

      product ->
        fetcher =
          Keyword.get(opts, :fetch, fn url ->
            case Application.get_env(:e_any_panel, :price_fetch_fun) do
              fun when is_function(fun, 1) -> fun.(url)
              _ -> EAnyPanel.HttpClient.get_public(url)
            end
          end)

        excerpt =
          case fetcher.(product.url) do
            {:ok, body} -> AiReader.page_text(body) |> String.slice(0, 3500)
            _ -> ""
          end

        prompt =
          [
            "Bu ürünün güncel satış fiyatını bul. Yalnızca JSON ver: {\"amount\":\"12.50\",\"currency\":\"TRY\"}.",
            "Ürün: #{product.title}",
            "Adres: #{product.url}",
            if(excerpt == "", do: nil, else: "Sayfa metni:\n#{excerpt}")
          ]
          |> Enum.reject(&is_nil/1)
          |> Enum.join("\n")

        {:ok, %{product: product, prompt: prompt, href: grok_href(product, prompt)}}
    end
  end

  def record_grok_reply(user_id, id, reply) do
    case get(user_id, id) do
      nil ->
        {:error, :not_found}

      product ->
        case parse_grok_reply(reply) do
          {:ok, amount, currency} ->
            record(product, %{
              amount: amount,
              currency: currency || product.currency,
              source: "grok"
            })

          :error ->
            {:error, :invalid_amount}
        end
    end
  end

  def parse_grok_reply(reply) when is_binary(reply) do
    json =
      case Regex.run(~r/\{[^{}]*"amount"[^{}]*\}/s, reply) do
        [match] -> match
        _ -> nil
      end

    parsed =
      if json do
        case Jason.decode(json) do
          {:ok, %{"amount" => amount} = map} ->
            case Extractor.parse_amount(amount) do
              {:ok, decimal} -> {:ok, decimal, currency_from(map["currency"])}
              :error -> :error
            end

          _ ->
            :error
        end
      else
        :error
      end

    case parsed do
      {:ok, amount, currency} ->
        if Decimal.compare(amount, 0) == :gt, do: {:ok, amount, currency}, else: :error

      :error ->
        parse_reply_number(reply)
    end
  end

  def parse_grok_reply(_), do: :error

  defp parse_reply_number(reply) do
    case Regex.run(~r/(\d{1,3}(?:[.\s]\d{3})*(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)/, reply) do
      [_, raw] ->
        case Extractor.parse_amount(raw) do
          {:ok, decimal} ->
            if Decimal.compare(decimal, 0) == :gt do
              {:ok, decimal, currency_from(reply)}
            else
              :error
            end

          :error ->
            :error
        end

      _ ->
        :error
    end
  end

  defp currency_from(value) when is_binary(value) do
    up = String.upcase(value)

    cond do
      String.contains?(up, "TRY") or String.contains?(value, "₺") or String.contains?(up, " TL") ->
        "TRY"

      String.contains?(up, "EUR") or String.contains?(value, "€") ->
        "EUR"

      String.contains?(up, "USD") or String.contains?(value, "$") ->
        "USD"

      String.match?(up, ~r/^[A-Z]{3}$/) ->
        up

      true ->
        nil
    end
  end

  defp currency_from(_), do: nil

  defp grok_href(product, prompt) do
    short =
      "Bu ürünün güncel satış fiyatını bul. Yalnızca JSON ver: {\"amount\":\"12.50\",\"currency\":\"TRY\"}. Ürün: #{product.title}. Adres: #{product.url}."

    query = if String.length(prompt) > 1500, do: short, else: prompt
    "https://grok.com/?q=" <> URI.encode(query, &URI.char_unreserved?/1)
  end

  def record_seen(user_id, id, amount, currency \\ nil) do
    case get(user_id, id) do
      nil ->
        {:error, :not_found}

      product ->
        case Extractor.parse_amount(amount) do
          {:ok, decimal} ->
            if Decimal.compare(decimal, 0) == :gt do
              record(product, %{
                amount: decimal,
                currency: blank_currency(currency) || product.currency,
                source: "manual"
              })
            else
              {:error, :invalid_amount}
            end

          :error ->
            {:error, :invalid_amount}
        end
    end
  end

  def delete(user_id, id) do
    case get(user_id, id) do
      nil -> {:error, :not_found}
      product -> Repo.delete(product)
    end
  end

  def refresh(%Product{} = product, opts \\ []) do
    fetcher =
      Keyword.get(opts, :fetch, fn url ->
        case Application.get_env(:e_any_panel, :price_fetch_fun) do
          fun when is_function(fun, 1) -> fun.(url)
          _ -> EAnyPanel.HttpClient.get_public(url)
        end
      end)

    case fetcher.(product.url) do
      {:ok, body} ->
        case extract_price(body, product) do
          {:ok, extracted} ->
            product = maybe_title(product, body, extracted)
            record(product, extracted)

          :error ->
            mark_error(product, :price_not_found)
            {:error, :price_not_found}
        end

      {:error, reason} ->
        mark_error(product, reason)
        {:error, reason}

      :error ->
        mark_error(product, :price_not_found)
        {:error, :price_not_found}
    end
  end

  defp extract_price(body, product) do
    case Extractor.extract(body, extractor(product.extractor)) do
      {:ok, extracted} -> {:ok, extracted}
      _ -> ai_price(body)
    end
  end

  defp ai_price(body) do
    case AiReader.read(body) do
      {:ok, extracted} -> {:ok, extracted}
      _ -> :error
    end
  end

  defp maybe_title(product, body, extracted) do
    derived = product.title == title_fallback(product.url)
    page_title = Map.get(extracted, :title) || page_title(body)

    if derived and is_binary(page_title) and String.trim(page_title) != "" do
      case product
           |> Ecto.Changeset.change(title: String.slice(String.trim(page_title), 0, 200))
           |> Repo.update() do
        {:ok, updated} -> updated
        _ -> product
      end
    else
      product
    end
  end

  defp title_fallback(url) when is_binary(url) do
    uri = URI.parse(url)
    host = uri.host || "ürün"
    path = uri.path || ""
    String.slice(String.trim("#{host}#{path}"), 0, 200)
  end

  defp title_fallback(_), do: "ürün"

  defp page_title(html) when is_binary(html) do
    og =
      case Regex.run(
             ~r/<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']/i,
             html
           ) do
        [_, value] -> value
        _ -> nil
      end

    title =
      case Regex.run(~r/<title[^>]*>(.*?)<\/title>/is, html) do
        [_, value] -> value
        _ -> nil
      end

    (og || title)
    |> case do
      nil -> nil
      value -> value |> String.replace(~r/\s+/, " ") |> String.trim()
    end
  end

  defp page_title(_), do: nil

  defp mark_error(product, reason) do
    product
    |> Ecto.Changeset.change(last_error: error_text(reason), last_checked_at: now())
    |> Repo.update()
  end

  defp error_text(:price_not_found), do: "Fiyat okunamadı"
  defp error_text(:fetch_failed), do: "Sayfa alınamadı"
  defp error_text(:blocked_url), do: "Adres engellendi"
  defp error_text(reason), do: reason |> to_string() |> String.slice(0, 120)

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp blank_currency(nil), do: nil
  defp blank_currency(""), do: nil
  defp blank_currency(value) when is_binary(value), do: value |> String.trim() |> String.upcase()
  defp blank_currency(_), do: nil

  def check_stale(limit \\ 10) do
    interval =
      Application.get_env(:e_any_panel, EAnyPanel.Prices.Scheduler, [])
      |> Keyword.get(:interval_ms, 6 * 60 * 60 * 1000)

    cutoff =
      DateTime.utc_now()
      |> DateTime.add(-div(interval, 1000), :second)
      |> DateTime.truncate(:second)

    Product
    |> where([p], is_nil(p.last_checked_at) or p.last_checked_at <= ^cutoff)
    |> order_by([p], asc: p.last_checked_at)
    |> limit(^limit)
    |> Repo.all()
    |> Enum.map(fn product ->
      case refresh(product) do
        {:ok, updated} -> {:ok, updated.id}
        {:error, reason} -> {:error, product.id, reason}
      end
    end)
  end

  defp record(product, extracted) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    detected = extracted.currency
    same_currency = currency_match?(product.currency, detected)

    {drop?, reason} =
      drop(extracted.amount, product.last_price, product.target_price, same_currency)

    Repo.transaction(fn ->
      {:ok, _} =
        %Snapshot{tracked_product_id: product.id}
        |> Snapshot.changeset(%{
          amount: extracted.amount,
          currency: detected || product.currency,
          source: extracted.source,
          fetched_at: now
        })
        |> Repo.insert()

      {:ok, updated} =
        product
        |> Ecto.Changeset.change(%{
          previous_price: product.last_price,
          last_price: extracted.amount,
          last_checked_at: now,
          price_drop: drop?,
          drop_reason: reason,
          last_error: nil
        })
        |> Repo.update()

      updated
    end)
  end

  defp drop(_price, _previous, _target, false), do: {false, "currency"}

  defp drop(price, previous, target, true) do
    below_target = match?(%Decimal{}, target) and Decimal.compare(price, target) != :gt
    below_last = match?(%Decimal{}, previous) and Decimal.compare(price, previous) == :lt

    reasons =
      Enum.filter(
        [
          below_target && "target",
          below_last && "last"
        ],
        &is_binary/1
      )

    case reasons do
      [] -> {false, nil}
      list -> {true, Enum.join(list, ",")}
    end
  end

  defp currency_match?(_product, nil), do: true
  defp currency_match?(_product, ""), do: true

  defp currency_match?(product, detected) do
    String.upcase(product || "TRY") == String.upcase(detected)
  end

  defp extractor("json_ld"), do: :json_ld
  defp extractor("open_graph"), do: :open_graph
  defp extractor("meta"), do: :meta
  defp extractor(_), do: :auto

  defp public_url?(url) do
    case EAnyPanel.HttpGuard.validate_url(url) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), blank_decimal(key, value)}
      {key, value} -> {key, blank_decimal(key, value)}
    end)
  end

  defp blank_decimal(key, "") when key in [:target_price, "target_price"], do: nil
  defp blank_decimal(_key, value), do: value
end
