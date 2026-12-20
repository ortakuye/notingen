defmodule EAnyPanel.Nodeingen.MerkleBatch do
  use Ecto.Schema
  import Ecto.Changeset

  schema "merkle_batches" do
    field :root_hash, :string
    field :adapter, :string, default: "none"
    field :status, :string, default: "pending"
    field :leaf_count, :integer, default: 0
    field :receipt, :map, default: %{}
    field :anchored_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:root_hash, :adapter, :status, :leaf_count, :receipt, :anchored_at])
    |> validate_required([:root_hash, :adapter, :status])
    |> validate_inclusion(:adapter, ~w(none opentimestamps base avalanche_c_chain))
    |> validate_inclusion(:status, ~w(pending anchored failed local))
  end
end
