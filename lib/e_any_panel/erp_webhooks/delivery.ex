defmodule EAnyPanel.ErpWebhooks.Delivery do
  use Ecto.Schema
  import Ecto.Changeset

  schema "webhook_deliveries" do
    belongs_to :envelope, EAnyPanel.ErpWebhooks.Envelope
    field :event, :string
    field :status, :string, default: "pending"
    field :attempts, :integer, default: 0
    field :next_attempt_at, :utc_datetime
    field :last_error, :string, default: ""
    field :response_status, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :envelope_id,
      :event,
      :status,
      :attempts,
      :next_attempt_at,
      :last_error,
      :response_status
    ])
    |> validate_required([:envelope_id, :event, :status])
    |> validate_inclusion(:status, ~w(pending delivered failed))
  end
end
