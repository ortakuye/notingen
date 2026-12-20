defmodule EAnyPanel.Nodeingen.Proof do
  use Ecto.Schema
  import Ecto.Changeset

  schema "crypto_proofs" do
    field :subject_type, :string
    field :subject_id, :string
    field :decision, :string, default: ""
    field :payload_hash, :string
    field :signature, :string
    field :public_key, :string
    field :algorithm, :string, default: "ed25519"
    field :signed_at, :utc_datetime
    belongs_to :merkle_batch, EAnyPanel.Nodeingen.MerkleBatch

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :subject_type,
      :subject_id,
      :decision,
      :payload_hash,
      :signature,
      :public_key,
      :algorithm,
      :signed_at,
      :merkle_batch_id
    ])
    |> validate_required([
      :subject_type,
      :subject_id,
      :payload_hash,
      :signature,
      :public_key,
      :signed_at
    ])
  end
end
