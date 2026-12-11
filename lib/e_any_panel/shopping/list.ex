defmodule EAnyPanel.Shopping.List do
  use Ecto.Schema
  import Ecto.Changeset

  schema "shopping_lists" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :name, :string
    has_many :items, EAnyPanel.Shopping.Item, foreign_key: :shopping_list_id

    timestamps(type: :utc_datetime)
  end

  def changeset(list, attrs) do
    list
    |> cast(attrs, [:name])
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> update_change(:name, &String.trim/1)
    |> unique_constraint([:user_id, :name])
  end
end
