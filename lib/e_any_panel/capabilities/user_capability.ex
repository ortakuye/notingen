defmodule EAnyPanel.Capabilities.UserCapability do
  use Ecto.Schema
  import Ecto.Changeset

  schema "user_capabilities" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :kind, :string
    field :status, :string, default: "off"
    field :config, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:kind, :status, :config])
    |> validate_required([:kind, :status])
    |> validate_inclusion(:status, ~w(on off))
    |> unique_constraint([:user_id, :kind])
  end
end
