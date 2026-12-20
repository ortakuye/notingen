defmodule EAnyPanel.ErpWebhooks.Envelope do
  use Ecto.Schema
  import Ecto.Changeset

  @sources ~w(erp crm bank sap other)

  schema "erp_approval_envelopes" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :vault_request, EAnyPanel.VaultRequests.Request
    field :source, :string
    field :external_ref, :string, default: ""
    field :idempotency_key, :string
    field :title, :string
    field :summary, :string, default: ""
    field :amount, :string
    field :currency, :string
    field :callback_url, :string
    field :metadata, :map, default: %{}
    field :status, :string, default: "pending"

    timestamps(type: :utc_datetime)
  end

  def sources, do: @sources

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :vault_request_id,
      :source,
      :external_ref,
      :idempotency_key,
      :title,
      :summary,
      :amount,
      :currency,
      :callback_url,
      :metadata,
      :status
    ])
    |> validate_required([:source, :idempotency_key, :title, :status])
    |> validate_inclusion(:source, @sources)
    |> validate_inclusion(:status, ~w(pending approved denied expired))
    |> unique_constraint([:user_id, :idempotency_key])
  end
end
