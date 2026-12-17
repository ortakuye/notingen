defmodule EAnyPanel.Content.Blocks.PriceWatch do
  use EAnyPanel.Content.BlockType,
    type: "price_watch",
    label: "Fiyat izleme",
    view_keys: [:prices]

  def default_attrs do
    %{
      "url" => "",
      "title" => "",
      "target_price" => nil,
      "currency" => "TRY",
      "last_price" => nil,
      "tracked_product_id" => nil
    }
  end

  def to_markdown(%{attrs: attrs}) do
    title = Map.get(attrs || %{}, "title", "Ürün")
    url = Map.get(attrs || %{}, "url", "")
    last = Map.get(attrs || %{}, "last_price")
    cur = Map.get(attrs || %{}, "currency", "TRY")
    price = if last, do: " — #{last} #{cur}", else: ""
    "📈 [#{title}](#{url})#{price}"
  end
end
