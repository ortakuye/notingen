defmodule EAnyPanel.Prices.Snapshot do
  use Ecto.Schema
  import Ecto.Changeset

  schema "price_snapshots" do
    belongs_to :tracked_product, EAnyPanel.Prices.Product
    field :amount, :decimal
    field :currency, :string
    field :source, :string
    field :fetched_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(snapshot, attrs) do
    snapshot
    |> cast(attrs, [:amount, :currency, :source, :fetched_at])
    |> validate_required([:amount, :fetched_at])
  end
end
