defmodule EAnyPanel.Node.ModuleRoute do
  @moduledoc "Per-user mapping of a module to this node or a remote self-host node."
  use Ecto.Schema
  import Ecto.Changeset

  schema "node_module_routes" do
    field :module_id, :string
    field :placement, :string, default: "local"
    field :remote_base_url, :string
    field :last_probe_ok, :boolean
    field :last_probe_at, :utc_datetime
    field :last_probe_node_name, :string
    field :last_probe_detail, :string

    belongs_to :user, EAnyPanel.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(route, attrs) do
    route
    |> cast(attrs, [
      :module_id,
      :placement,
      :remote_base_url,
      :last_probe_ok,
      :last_probe_at,
      :last_probe_node_name,
      :last_probe_detail
    ])
    |> validate_required([:module_id, :placement])
    |> validate_inclusion(:placement, EAnyPanel.Node.placements())
    |> validate_inclusion(:module_id, EAnyPanel.Node.module_ids())
    |> unique_constraint([:user_id, :module_id])
  end
end
