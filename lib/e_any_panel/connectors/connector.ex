defmodule EAnyPanel.Connectors.Connector do
  use Ecto.Schema
  import Ecto.Changeset

  schema "user_connectors" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :kind, :string
    field :status, :string, default: "off"
    field :label, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:user_id, :kind, :status, :label])
    |> validate_required([:user_id, :kind, :status])
    |> validate_inclusion(:status, ~w(on off linked))
    |> unique_constraint([:user_id, :kind])
  end
end
