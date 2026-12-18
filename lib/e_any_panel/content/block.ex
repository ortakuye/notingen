defmodule EAnyPanel.Content.Block do
  use Ecto.Schema
  import Ecto.Changeset

  @types ~w(paragraph heading todo checklist_item link price_watch password domain image file divider)

  schema "content_blocks" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :page, EAnyPanel.HubEntry, foreign_key: :page_id
    field :type, :string
    field :position, :integer, default: 0
    field :attrs, EAnyPanel.Vault.EncryptedMap
    field :checked, :boolean, default: false
    field :due_at, :utc_datetime
    field :notified_at, :utc_datetime
    field :legacy_table, :string
    field :legacy_id, :integer
    field :shareable, :boolean, default: true

    timestamps(type: :utc_datetime)
  end

  def types, do: @types

  def changeset(block, attrs) do
    block
    |> cast(attrs, [
      :type,
      :position,
      :attrs,
      :checked,
      :due_at,
      :notified_at,
      :legacy_table,
      :legacy_id,
      :shareable,
      :page_id
    ])
    |> validate_required([:type, :position, :page_id])
    |> validate_inclusion(:type, @types)
    |> put_password_shareable()
    |> unique_constraint([:legacy_table, :legacy_id])
  end

  defp put_password_shareable(changeset) do
    case get_field(changeset, :type) do
      type when type in ["password", "domain"] -> put_change(changeset, :shareable, false)
      _ -> changeset
    end
  end
end
