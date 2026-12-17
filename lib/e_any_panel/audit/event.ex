defmodule EAnyPanel.Audit.Event do
  use Ecto.Schema
  import Ecto.Changeset

  schema "audit_events" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :action, :string
    field :resource_type, :string, default: ""
    field :resource_id, :string
    field :actor_kind, :string, default: "user"
    field :tool, :string, default: ""
    field :ip, :string, default: ""
    field :details, :map, default: %{}

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :user_id,
      :action,
      :resource_type,
      :resource_id,
      :actor_kind,
      :tool,
      :ip,
      :details
    ])
    |> validate_required([:user_id, :action])
  end
end
