defmodule EAnyPanel.HubEntryRevision do
  use Ecto.Schema
  import Ecto.Changeset

  schema "hub_entry_revisions" do
    belongs_to :hub_entry, EAnyPanel.HubEntry
    belongs_to :user, EAnyPanel.Accounts.User

    field :rev, :integer
    field :title, :string
    field :body, EAnyPanel.Vault.EncryptedString
    field :source, :string, default: "autosave"

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(revision, attrs) do
    revision
    |> cast(attrs, [:rev, :title, :body, :source])
    |> validate_required([:rev, :title, :source])
    |> validate_number(:rev, greater_than: 0)
    |> unique_constraint([:hub_entry_id, :rev])
  end
end
