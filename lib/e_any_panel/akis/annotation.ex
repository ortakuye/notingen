defmodule EAnyPanel.Akis.Annotation do
  use Ecto.Schema
  import Ecto.Changeset

  schema "akis_annotations" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :target_kind, :string
    field :target_id, :integer
    field :body, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:target_kind, :target_id, :body])
    |> validate_required([:target_kind, :target_id, :body])
    |> validate_inclusion(:target_kind, ~w(item post))
    |> validate_length(:body, min: 1, max: 2000)
  end
end
