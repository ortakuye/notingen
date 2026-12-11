defmodule EAnyPanel.VaultRequests.Request do
  use Ecto.Schema
  import Ecto.Changeset

  @scopes ~w(use reveal)
  @item_kinds ~w(password bookmark note link device_secret)
  @delivery ~w(brokered sealed plain)
  @statuses ~w(pending approved denied revoked expired used)

  schema "vault_requests" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :action, :string, default: "use"
    field :title, :string
    field :status, :string, default: "pending"
    field :reason, :string, default: ""
    field :requested_by, :string, default: "mcp"
    field :agent_name, :string, default: ""
    field :agent_token_prefix, :string, default: ""
    field :purpose, :string, default: ""
    field :scope, :string, default: "use"
    field :target, :string, default: ""
    field :item_kind, :string, default: "password"
    field :item_query, :string, default: ""
    field :item_id, :string
    field :ttl_seconds, :integer, default: 300
    field :delivery_mode, :string, default: "brokered"
    field :agent_public_key, :string
    field :device_only, :boolean, default: false
    field :flagged_external, :boolean, default: false
    field :flag_reason, :string, default: ""
    field :grant_until, :utc_datetime
    field :approved_at, :utc_datetime
    field :denied_at, :utc_datetime
    field :revoked_at, :utc_datetime
    field :used_at, :utc_datetime
    field :expires_at, :utc_datetime
    field :grant_token_hash, :string
    field :sealed_blob, :binary
    field :delivery_note, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def scopes, do: @scopes
  def item_kinds, do: @item_kinds
  def delivery_modes, do: @delivery
  def statuses, do: @statuses

  def changeset(req, attrs) do
    req
    |> cast(attrs, [
      :action,
      :title,
      :status,
      :reason,
      :requested_by,
      :agent_name,
      :agent_token_prefix,
      :purpose,
      :scope,
      :target,
      :item_kind,
      :item_query,
      :item_id,
      :ttl_seconds,
      :delivery_mode,
      :agent_public_key,
      :device_only,
      :flagged_external,
      :flag_reason,
      :grant_until,
      :approved_at,
      :denied_at,
      :revoked_at,
      :used_at,
      :expires_at,
      :grant_token_hash,
      :sealed_blob,
      :delivery_note
    ])
    |> validate_required([:title, :status, :scope, :item_kind, :delivery_mode])
    |> validate_inclusion(:scope, @scopes)
    |> validate_inclusion(:item_kind, @item_kinds)
    |> validate_inclusion(:delivery_mode, @delivery)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:ttl_seconds, greater_than: 0, less_than_or_equal_to: 86_400)
    |> validate_length(:title, max: 200)
    |> validate_length(:purpose, max: 500)
    |> validate_length(:target, max: 500)
  end
end
