defmodule EAnyPanel.PricesTest do
  use EAnyPanel.DataCase, async: true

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
