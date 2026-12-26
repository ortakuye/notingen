defmodule EAnyPanel.AkisTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Akis, Capabilities, Hub, Messaging}

  @rss """
  <?xml version="1.0"?>
  <rss version="2.0"><channel>
    <title>Test Kaynak</title>
    <item>
      <title>RSS kart</title>
      <link>https://example.com/rss-item</link>
      <guid>rss-1</guid>
      <description>Özet</description>
    </item>
  </channel></rss>
  """

  setup do
    Application.put_env(:e_any_panel, :akis_http_fun, fn url ->
      cond do
        String.contains?(url, "feed") -> {:ok, @rss}
        String.contains?(url, "oembed") -> {:error, :fetch_failed}
        true -> {:ok, "<html><head><title>Pinned</title></head></html>"}
      end
    end)

    Application.put_env(:e_any_panel, :link_preview_fun, fn url ->
      {:ok,
       %{
         url: url,
         domain: URI.parse(url).host,
         title: "Önizleme",
         description: "Kısa açıklama",
         image_url: nil,
         favicon_url: nil,
         status: "ok"
       }}
    end)

    on_exit(fn ->
      Application.delete_env(:e_any_panel, :akis_http_fun)
      Application.delete_env(:e_any_panel, :link_preview_fun)
    end)

    :ok
  end

  defp user!(prefix) do
    Accounts.create_user!(%{
      email: "#{prefix}#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  defp enable!(user) do
    {:ok, _} = Capabilities.enable(user.id, "akis")
    user
  end

  test "module stays off until enabled" do
    user = user!("akisoff")
    refute Akis.enabled?(user.id)
    assert {:error, :capability_disabled} = Akis.pin_url(user.id, "https://example.com/a")
  end

  test "pins a url as a private card and falls back when preview is thin" do
    user = user!("pin") |> enable!()
    assert {:ok, item} = Akis.pin_url(user.id, "https://example.com/watch")
    assert item.title == "Önizleme"
    assert item.url == "https://example.com/watch"
    [card] = Akis.list_personal(user.id)
    refute card.published?
    assert Akis.list_shared(user.id) == []
  end

  test "blocks private urls" do
    user = user!("ssrf") |> enable!()
    assert {:error, :blocked_url} = Akis.pin_url(user.id, "http://127.0.0.1/secret")
    assert {:error, :invalid_url} = Akis.add_feed(user.id, "http://10.0.0.8/feed.xml")
  end

  test "adds rss feed, caches, and lists items" do
    user = user!("rss") |> enable!()
    assert {:ok, feed} = Akis.add_feed(user.id, "https://example.com/feed.xml")
    assert feed.title == "Test Kaynak"
    cards = Akis.list_personal(user.id)
    assert Enum.any?(cards, &(&1.title == "RSS kart"))

    assert {:ok, _} = Akis.refresh_feed(user.id, feed.id)
    assert length(Akis.list_personal(user.id)) == 1
  end

  test "publish, vote, annotate, pin to notes, and send" do
    owner = user!("own") |> enable!()
    friend = user!("peer") |> enable!()
    {:ok, item} = Akis.pin_url(owner.id, "https://example.com/idea", tags: "#Fikri")

    assert {:ok, post} = Akis.publish_item(owner.id, item.id, %{"category" => "Fikir"})
    assert post.category == "Fikir"
    [shared] = Akis.list_shared(friend.id, category: "Fikir")
    assert shared.record_id == post.id

    assert {:ok, :voted} = Akis.toggle_vote(friend.id, "post", post.id)
    [shared] = Akis.list_shared(friend.id)
    assert shared.vote_count == 1
    assert shared.voted?

    assert {:ok, :unvoted} = Akis.toggle_vote(friend.id, "post", post.id)
    [shared] = Akis.list_shared(friend.id)
    assert shared.vote_count == 0

    assert {:ok, _} = Akis.add_annotation(friend.id, "post", post.id, "Üstüne not")
    [shared] = Akis.list_shared(friend.id)
    assert Enum.any?(shared.annotations, &(&1.body == "Üstüne not"))

    assert {:ok, note} = Akis.pin_to_notes(friend.id, "post", post.id, "benim notum")
    saved = Hub.get!(friend.id, note.id)
    assert saved.url == "https://example.com/idea"
    assert saved.visibility == "private"
    assert saved.body =~ "benim notum"

    assert {:ok, msg} = Akis.send_to_friend(owner.id, friend.id, "item", item.id, "bak buna")
    assert msg.body =~ "bak buna"
    convs = Messaging.list_conversations(friend.id)
    assert convs != []
  end

  test "idea publish stays private until the owner publishes" do
    user = user!("idea") |> enable!()

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Gizli fikir",
        "body" => "henüz değil",
        "status" => "open",
        "minutes" => 0
      })

    assert note.visibility == "private"
    assert Akis.list_shared(user.id) == []

    assert {:ok, post} =
             Akis.publish_idea(user.id, %{
               "title" => "Açık fikir",
               "body" => "merhaba",
               "category" => "Fikir",
               "tags" => "#Fikri"
             })

    assert post.title == "Açık fikir"
    assert Enum.any?(Akis.list_shared(user.id, hashtag: "#Fikri"), &(&1.title == "Açık fikir"))
  end

  test "hashtag and vote sort" do
    user = user!("sort") |> enable!()

    {:ok, a} =
      Akis.publish_idea(user.id, %{"title" => "Az oy", "category" => "Not", "tags" => "#alfa"})

    {:ok, b} =
      Akis.publish_idea(user.id, %{"title" => "Cok oy", "category" => "Fikir", "tags" => "#Fikri"})

    {:ok, :voted} = Akis.toggle_vote(user.id, "post", b.id)

    [first | _] = Akis.list_shared(user.id, sort: "oylar")
    assert first.record_id == b.id
    assert Enum.any?(Akis.list_shared(user.id, hashtag: "Fikri"), &(&1.record_id == b.id))
    refute Enum.any?(Akis.list_shared(user.id, category: "Fikir"), &(&1.record_id == a.id))
  end
end
