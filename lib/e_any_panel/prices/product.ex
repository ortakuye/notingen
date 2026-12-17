defmodule EAnyPanel.Prices.Product do
  use Ecto.Schema
  import Ecto.Changeset

  schema "tracked_products" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :url, :string
    field :title, :string
    field :target_price, :decimal
    field :currency, :string, default: "TRY"
    field :last_price, :decimal
    field :previous_price, :decimal
    field :last_checked_at, :utc_datetime
    field :price_drop, :boolean, default: false
    field :drop_reason, :string
    field :last_error, :string
    field :extractor, :string, default: "auto"
    has_many :snapshots, EAnyPanel.Prices.Snapshot, foreign_key: :tracked_product_id

    timestamps(type: :utc_datetime)
  end

  def changeset(product, attrs) do
    product
    |> cast(blank_target(attrs), [:url, :title, :target_price, :currency, :extractor])
    |> validate_required([:url])
    |> put_default_title()
    |> validate_required([:title])
    |> validate_inclusion(:extractor, ~w(auto json_ld open_graph meta))
    |> validate_length(:title, max: 200)
    |> validate_length(:currency, max: 8)
    |> update_change(:currency, &normalize_currency/1)
    |> update_change(:url, &String.trim/1)
    |> unique_constraint([:user_id, :url])
  end

  defp put_default_title(changeset) do
    title = get_field(changeset, :title)
    url = get_field(changeset, :url)

    if is_binary(title) and String.trim(title) != "" do
      changeset
    else
      put_change(changeset, :title, title_from_url(url))
    end
  end

  defp title_from_url(url) when is_binary(url) do
    uri = URI.parse(url)
    host = uri.host || "ürün"
    path = uri.path || ""
    String.slice(String.trim("#{host}#{path}"), 0, 200)
  end

  defp title_from_url(_), do: "ürün"

  defp blank_target(attrs) when is_map(attrs) do
    Enum.reduce(["target_price", :target_price], attrs, fn key, acc ->
      if Map.get(acc, key) == "", do: Map.put(acc, key, nil), else: acc
    end)
  end

  defp blank_target(attrs), do: attrs

  defp normalize_currency(nil), do: "TRY"
  defp normalize_currency(""), do: "TRY"

  defp normalize_currency(value) do
    value |> String.trim() |> String.upcase()
  end
end
