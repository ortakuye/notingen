defmodule EAnyPanel.VaultRequests.Request do
  use Ecto.Schema
  import Ecto.Changeset

  schema "vault_requests" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :action, :string
    field :title, :string
    field :status, :string, default: "pending"
    field :reason, :string, default: ""
    field :requested_by, :string, default: "mcp"

    timestamps(type: :utc_datetime)
  end

  def changeset(req, attrs) do
    req
    |> cast(attrs, [:action, :title, :status, :reason, :requested_by])
    |> validate_required([:action, :title, :status])
    |> validate_inclusion(:action, ~w(store reveal copy rotate delete))
    |> validate_inclusion(:status, ~w(pending approved denied))
    |> validate_length(:title, max: 200)
  end
end
