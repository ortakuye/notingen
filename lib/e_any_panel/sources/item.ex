defmodule EAnyPanel.Sources.Item do
  use Ecto.Schema
  import Ecto.Changeset

  schema "source_items" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :account, EAnyPanel.Sources.Account, foreign_key: :source_account_id
    belongs_to :hub_entry, EAnyPanel.HubEntry
    field :external_id, :string
    field :source_url, :string, default: ""
    field :source_kind, :string
    field :source_deleted, :boolean, default: false
    field :user_hidden, :boolean, default: false

    timestamps(type: :utc_datetime)
  end

  def changeset(item, attrs) do
    item
    |> cast(attrs, [
      :user_id,
      :source_account_id,
      :hub_entry_id,
      :external_id,
      :source_url,
      :source_kind,
      :source_deleted,
      :user_hidden
    ])
    |> validate_required([:user_id, :external_id, :source_kind])
    |> unique_constraint([:user_id, :source_kind, :external_id],
      name: :source_items_user_kind_external_index
    )
  end
end
