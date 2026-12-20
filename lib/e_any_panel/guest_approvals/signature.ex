defmodule EAnyPanel.GuestApprovals.Signature do
  use Ecto.Schema
  import Ecto.Changeset

  schema "guest_signatures" do
    belongs_to :share, EAnyPanel.GuestApprovals.Share, foreign_key: :guest_share_id
    field :signer_name, :string
    field :method, :string
    field :legal_claim, :string
    field :payload_hash, :string
    field :artifact_hash, :string
    field :artifact_svg, :string
    field :cert_metadata, :map, default: %{}
    field :proof_id, :integer
    field :signed_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :guest_share_id,
      :signer_name,
      :method,
      :legal_claim,
      :payload_hash,
      :artifact_hash,
      :artifact_svg,
      :cert_metadata,
      :proof_id,
      :signed_at
    ])
    |> validate_required([
      :guest_share_id,
      :signer_name,
      :method,
      :legal_claim,
      :payload_hash,
      :signed_at
    ])
    |> validate_inclusion(:method, ~w(pin wet scanned esign))
    |> validate_length(:signer_name, min: 1, max: 120)
  end
end
