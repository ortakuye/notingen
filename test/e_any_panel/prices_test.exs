defmodule EAnyPanel.PricesTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Prices}
  alias EAnyPanel.Prices.Extractor

  @json_ld """
  <html><head>
  <script type="application/ld+json">
  {"@type":"Product","name":"Kablo","offers":{"@type":"Offer","price":"1.299,90","priceCurrency":"TRY"}}
  </script>
  </head></html>
  """

  test "extracts json-ld, open graph and meta prices" do
    assert {:ok, %{amount: amount, source: "json-ld", currency: "TRY"}} =
             Extractor.extract(@json_ld)

    assert Decimal.equal?(amount, Decimal.new("1299.90"))

    og =
      ~s(<meta property="product:price:amount" content="19.90"><meta property="product:price:currency" content="EUR">)

    assert {:ok, %{source: "open-graph", currency: "EUR"}} = Extractor.extract(og)

    meta = ~s(<meta itemprop="price" content="42"><meta itemprop="priceCurrency" content="TRY">)
    assert {:ok, %{source: "meta"}} = Extractor.extract(meta)
  end

  test "flags a drop below the target and then the last price" do
    user = user()

    {:ok, product} =
      Prices.create(user.id, %{
        "url" => "https://shop.example/kablo",
        "title" => "Kablo",
        "target_price" => "1500",
        "currency" => "TRY"
      })

    {:ok, first} = Prices.refresh(product, fetch: fn _ -> {:ok, @json_ld} end)
    assert first.price_drop
    assert first.drop_reason == "target"
    assert [_] = Prices.snapshots(first)

    lower = String.replace(@json_ld, "1.299,90", "900")
    {:ok, second} = Prices.refresh(first, fetch: fn _ -> {:ok, lower} end)
    assert second.drop_reason =~ "last"
    assert length(Prices.snapshots(second)) == 2
  end

  test "does not flag a drop when the page currency differs" do
    user = user()

    {:ok, product} =
      Prices.create(user.id, %{
        "url" => "https://shop.example/other",
        "title" => "X",
        "target_price" => "100",
        "currency" => "TRY"
      })

    html =
      ~s(<meta property="product:price:amount" content="1"><meta property="product:price:currency" content="USD">)

    {:ok, checked} = Prices.refresh(product, fetch: fn _ -> {:ok, html} end)
    refute checked.price_drop
    assert checked.drop_reason == "currency"
  end

  test "watch keeps the product and can use an AI price when markup has none" do
    user = user()

    Application.put_env(:e_any_panel, :price_ai_fun, fn _html ->
      {:ok, %{"amount" => "42,50", "currency" => "TRY", "title" => "AI ürün"}}
    end)

    on_exit(fn -> Application.delete_env(:e_any_panel, :price_ai_fun) end)

    {:ok, product} =
      Prices.watch(
        user.id,
        %{"url" => "https://shop.example/ai", "currency" => "TRY"},
        fetch: fn _ -> {:ok, "<html><title>Mağaza</title><p>fiyat yok</p></html>"} end
      )

    assert product.title == "AI ürün" or Decimal.equal?(product.last_price, Decimal.new("42.50"))
    assert Decimal.equal?(product.last_price, Decimal.new("42.50"))
    assert [%{source: "ai"}] = Prices.snapshots(product)
  end

  test "a seen price is stored in the history" do
    user = user()

    {:ok, product} =
      Prices.create(user.id, %{
        "url" => "https://shop.example/elle",
        "title" => "Elle",
        "currency" => "TRY"
      })

    {:ok, updated} = Prices.record_seen(user.id, product.id, "18,90")
    assert Decimal.equal?(updated.last_price, Decimal.new("18.90"))
    assert [%{source: "manual"}] = Prices.snapshots(updated)
  end

  test "watching the same url again refreshes the existing product" do
    user = user()

    {:ok, first} =
      Prices.watch(
        user.id,
        %{"url" => "https://shop.example/again", "title" => "Tekrar", "currency" => "TRY"},
        fetch: fn _ -> {:ok, @json_ld} end
      )

    {:ok, second} =
      Prices.watch(
        user.id,
        %{"url" => "https://shop.example/again", "title" => "Tekrar"},
        fetch: fn _ -> {:ok, String.replace(@json_ld, "1.299,90", "800")} end
      )

    assert second.id == first.id
    assert Decimal.equal?(second.last_price, Decimal.new("800"))
    assert length(Prices.snapshots(second)) == 2
    assert Decimal.equal?(Prices.lowest_prices(user.id)[second.id], Decimal.new("800"))
  end

  test "target price can be edited" do
    user = user()

    {:ok, product} =
      Prices.create(user.id, %{
        "url" => "https://shop.example/edit",
        "title" => "Eski",
        "target_price" => "10",
        "currency" => "TRY"
      })

    {:ok, updated} =
      Prices.update(user.id, product.id, %{"title" => "Yeni", "target_price" => "25"})

    assert updated.title == "Yeni"
    assert Decimal.equal?(updated.target_price, Decimal.new("25"))
  end

  test "a Grok membership reply records the price" do
    user = user()

    {:ok, product} =
      Prices.create(user.id, %{
        "url" => "https://shop.example/grok",
        "title" => "Grok ürün",
        "currency" => "TRY"
      })

    assert {:ok, prepared} =
             Prices.grok_prompt(user.id, product.id,
               fetch: fn _ -> {:ok, "<html><title>Grok ürün</title><p>Sepet</p></html>"} end
             )

    assert prepared.prompt =~ "https://shop.example/grok"
    assert prepared.href =~ "https://grok.com/?q="

    {:ok, updated} =
      Prices.record_grok_reply(
        user.id,
        product.id,
        ~s(Güncel fiyat: {"amount":"349,90","currency":"TRY"})
      )

    assert Decimal.equal?(updated.last_price, Decimal.new("349.90"))
    assert [%{source: "grok"}] = Prices.snapshots(updated)
  end

  test "refuses a private product url" do
    user = user()

    assert {:error, :blocked_url} =
             Prices.create(user.id, %{url: "http://127.0.0.1/admin", title: "Yerel"})
  end

  defp user do
    Accounts.create_user!(%{
      email: "price#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end
end
