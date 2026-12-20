defmodule EAnyPanel.GuestApprovals.Share do
  use Ecto.Schema
  import Ecto.Changeset

  schema "guest_shares" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :page, EAnyPanel.HubEntry, foreign_key: :page_id
    field :token_hash, :string
    field :token_prefix, :string, default: ""
    field :expires_at, :utc_datetime
    field :allowed_block_ids, {:array, :integer}, default: []
    field :include_body, :boolean, default: false
    field :signature_tier, :string, default: "pin"
    field :pin_hash, :string
    field :status, :string, default: "open"

    has_many :signatures, EAnyPanel.GuestApprovals.Signature, foreign_key: :guest_share_id

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :token_hash,
      :token_prefix,
      :expires_at,
      :allowed_block_ids,
      :include_body,
      :signature_tier,
      :pin_hash,
      :status,
      :page_id
    ])
    |> validate_required([:token_hash, :expires_at, :page_id, :signature_tier, :status])
    |> validate_inclusion(:signature_tier, ~w(pin wet scanned esign))
    |> validate_inclusion(:status, ~w(open signed expired revoked))
    |> unique_constraint(:token_hash)
  end
end
