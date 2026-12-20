defmodule EAnyPanel.Nodeingen.Identity do
  use Ecto.Schema
  import Ecto.Changeset

  schema "node_identities" do
    field :did, :string
    field :public_key, :string
    field :private_key, EAnyPanel.Vault.EncryptedString
    field :hmac_secret, EAnyPanel.Vault.EncryptedString
    field :anchor_adapter, :string, default: "none"
    field :anchor_config, :map, default: %{}
    field :anchor_secret, EAnyPanel.Vault.EncryptedString

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :did,
      :public_key,
      :private_key,
      :hmac_secret,
      :anchor_adapter,
      :anchor_config,
      :anchor_secret
    ])
    |> validate_required([:did, :public_key, :private_key, :hmac_secret, :anchor_adapter])
    |> validate_inclusion(:anchor_adapter, ~w(none opentimestamps base avalanche_c_chain))
    |> unique_constraint(:did)
  end
end
