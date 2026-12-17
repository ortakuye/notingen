defmodule EAnyPanel.VaultRequests.Approver do
  use Ecto.Schema
  import Ecto.Changeset

  @roles ~w(owner approver)
  @statuses ~w(pending approved denied)

  schema "vault_request_approvers" do
    belongs_to :vault_request, EAnyPanel.VaultRequests.Request
    belongs_to :user, EAnyPanel.Accounts.User
    field :role, :string, default: "approver"
    field :status, :string, default: "pending"
    field :note, :string, default: ""
    field :decided_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def roles, do: @roles
  def statuses, do: @statuses

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:vault_request_id, :user_id, :role, :status, :note, :decided_at])
    |> validate_required([:vault_request_id, :user_id, :role, :status])
    |> validate_inclusion(:role, @roles)
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint([:vault_request_id, :user_id])
  end
end
