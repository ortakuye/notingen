defmodule EAnyPanel.ShoppingTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.{Accounts, Shopping}

  test "keeps separate lists, quantities and checked state" do
    user = user()
    {:ok, market} = Shopping.create_list(user.id, %{name: "Market"})
    {:ok, other} = Shopping.create_list(user.id, %{name: "Eczane"})
    {:ok, item} = Shopping.add_item(user.id, "Market", %{"name" => "Süt", "quantity" => "2"})

    assert item.quantity == "2"
    assert [%{name: "Süt"}] = Shopping.list_items(user.id, market.id)
    assert Shopping.list_items(user.id, other.id) == []

    {:ok, checked} = Shopping.toggle_item(user.id, item.id)
    assert checked.checked

    assert Shopping.list_items(
             Accounts.create_user!(%{
               email: "o#{System.unique_integer([:positive])}@test.local",
               password: "Testing123!",
               role: "admin"
             }).id
           ) == []
  end

  defp user do
    Accounts.create_user!(%{
      email: "shop#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end
end
