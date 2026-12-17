defmodule EAnyPanel.Content.Template do
  use Ecto.Schema
  import Ecto.Changeset

  schema "content_templates" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :slug, :string
    field :title, :string
    field :description, :string, default: ""
    field :builtin, :boolean, default: false
    field :blocks, EAnyPanel.Vault.EncryptedMap

    timestamps(type: :utc_datetime)
  end

  def changeset(template, attrs) do
    template
    |> cast(attrs, [:slug, :title, :description, :builtin, :blocks])
    |> validate_required([:slug, :title])
    |> validate_length(:slug, max: 80)
    |> validate_length(:title, max: 120)
    |> unique_constraint([:user_id, :slug])
  end
end
