defmodule EAnyPanel.EmergencyVault.Trustee do
  use Ecto.Schema
  import Ecto.Changeset

  schema "emergency_vault_trustees" do
    belongs_to :rule, EAnyPanel.EmergencyVault.Rule
    belongs_to :user, EAnyPanel.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:rule_id, :user_id])
    |> validate_required([:rule_id, :user_id])
    |> unique_constraint([:rule_id, :user_id])
  end
end
