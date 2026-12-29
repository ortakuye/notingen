defmodule EAnyPanel.CardsHashtagsTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Cards}

  defp user! do
    Accounts.create_user!(%{
      email: "hash#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "create extracts hashtags and list/search/hashtags see them" do
    u = user!()

    assert {:ok, card} =
             Cards.create(u.id, %{
               "title" => "Fikir",
               "body" => "Ilk taslak #Fikri",
               "tags" => ""
             })

    assert card.tags =~ "Fikri"
    assert "Fikri" in card.hashtags
    assert Enum.any?(Cards.list(u.id, q: "Fikri"), &(&1.id == card.id))
    assert Enum.any?(Cards.list(u.id, tag: "#Fikri"), &(&1.id == card.id))
    assert {:ok, %{items: tags}} = Cards.hashtags(u.id)
    assert "Fikri" in tags
  end

  test "update can retag a hub note" do
    u = user!()
    assert {:ok, card} = Cards.create(u.id, %{"title" => "SAP", "body" => "kontrol"})
    assert {:ok, updated} = Cards.update(u.id, card.id, %{"tags" => "Fikri, SAP"})
    assert updated.tags =~ "Fikri"
    assert updated.tags =~ "SAP"
  end
end
