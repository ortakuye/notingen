defmodule EAnyPanel.Shopping.Item do
  use Ecto.Schema
  import Ecto.Changeset

  schema "shopping_items" do
    belongs_to :shopping_list, EAnyPanel.Shopping.List
    belongs_to :user, EAnyPanel.Accounts.User
    field :name, :string
    field :quantity, :string, default: "1"
    field :checked, :boolean, default: false
    field :position, :integer, default: 0

    timestamps(type: :utc_datetime)
  end

  def changeset(item, attrs) do
    item
    |> cast(attrs, [:name, :quantity, :checked, :position])
    |> validate_required([:name])
    |> validate_length(:name, max: 200)
    |> validate_length(:quantity, max: 40)
    |> update_change(:name, &String.trim/1)
    |> update_change(:quantity, fn
      nil -> "1"
      "" -> "1"
      quantity -> String.trim(quantity)
    end)
  end
end
