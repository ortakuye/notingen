defmodule EAnyPanel.Memory.Item do
  use Ecto.Schema
  import Ecto.Changeset

  schema "memory_items" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :body, :string
    field :sensitivity, :string, default: "personal"
    field :source, :string, default: "mcp"
    field :tags, :string, default: ""
    field :project, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def changeset(item, attrs) do
    item
    |> cast(attrs, [:body, :sensitivity, :source, :tags, :project])
    |> validate_required([:body])
    |> validate_inclusion(:sensitivity, ~w(public internal personal sensitive))
    |> validate_length(:body, max: 8000)
  end
end
