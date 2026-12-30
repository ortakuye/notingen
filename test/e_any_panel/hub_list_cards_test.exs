defmodule EAnyPanel.HubListCardsTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Hub}

  test "list cards keep a snippet and drop the body" do
    user =
      Accounts.create_user!(%{
        email: "cards#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    {:ok, _} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Kart",
        "body" => "Gizli gövde metni burada durur",
        "status" => "open"
      })

    [card] = Hub.list_cards(user.id, "note", "", "")
    assert card.body == nil
    assert card.snippet =~ "Gizli gövde"
    refute card.snippet =~ "body"
  end
end
