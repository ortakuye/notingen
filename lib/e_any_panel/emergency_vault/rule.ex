defmodule EAnyPanel.EmergencyVault.Rule do
  use Ecto.Schema
  import Ecto.Changeset

  schema "emergency_vault_rules" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :page, EAnyPanel.HubEntry, foreign_key: :page_id
    field :label, :string, default: "Acil kasa"
    field :required_approvals, :integer, default: 2
    field :inactivity_days, :integer
    field :cancel_window_hours, :integer, default: 24
    field :last_checkin_at, :utc_datetime
    field :status, :string, default: "armed"
    field :vault_request_id, :integer
    field :unlock_requested_at, :utc_datetime

    has_many :trustees, EAnyPanel.EmergencyVault.Trustee, foreign_key: :rule_id

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :page_id,
      :label,
      :required_approvals,
      :inactivity_days,
      :cancel_window_hours,
      :last_checkin_at,
      :status,
      :vault_request_id,
      :unlock_requested_at
    ])
    |> validate_required([:label, :required_approvals, :last_checkin_at, :status])
    |> validate_inclusion(:status, ~w(armed pending_unlock unlocked cancelled))
    |> validate_number(:required_approvals, greater_than: 0, less_than_or_equal_to: 20)
  end
end
