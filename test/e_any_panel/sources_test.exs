defmodule EAnyPanel.SourcesTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Blog, Hub, Sources}

  defp user! do
    Accounts.create_user!(%{
      email: "src#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  defp rss_xml(guid, title) do
    """
    <?xml version="1.0"?>
    <rss version="2.0"><channel>
      <title>Deneme Blog</title>
      <item>
        <title>#{title}</title>
        <link>https://example.com/#{guid}</link>
        <guid>#{guid}</guid>
        <description>Merhaba</description>
      </item>
    </channel></rss>
    """
  end

  test "rss import stays hidden, show publishes, resync does not republish, and dedupes" do
    user = user!()
    {:ok, _} = Blog.activate(user, "kaynak#{user.id}")

    Application.put_env(:e_any_panel, :sources_fetch_fun, fn _url ->
      {:ok, rss_xml("yazi-1", "Ilk yazi")}
    end)

    assert {:ok, account} = Sources.connect_rss(user, "https://example.com/feed")
    assert Sources.waiting_count(user.id) == 1
    [item] = Sources.waiting(user.id)
    note = Hub.get!(user.id, item.hub_entry_id)
    assert note.visibility == "private"
    assert Blog.published_post_for_note(user.id, note.id) == nil

    assert {:ok, _} = Sources.show(user, item.id)
    assert Blog.published_post_for_note(user.id, note.id)
    assert Sources.waiting_count(user.id) == 0

    assert {:ok, _} = Sources.hide(user, item.id)
    assert Blog.published_post_for_note(user.id, note.id) == nil

    assert {:ok, _} = Sources.sync_account(user.id, account.id)
    assert Blog.published_post_for_note(user.id, note.id) == nil
    assert Sources.waiting_count(user.id) == 1

    items = EAnyPanel.Repo.all(EAnyPanel.Sources.Item)
    assert length(Enum.filter(items, &(&1.user_id == user.id))) == 1
  after
    Application.delete_env(:e_any_panel, :sources_fetch_fun)
  end

  test "a Blogger address is discovered from the normal page" do
    user = user!()

    Application.put_env(:e_any_panel, :sources_fetch_fun, fn url ->
      if String.contains?(url, "/feeds/posts/default") do
        {:ok, rss_xml("blogger-1", "Blogger yazisi")}
      else
        {:ok, "<html><body>Blogger</body></html>"}
      end
    end)

    assert {:ok, account} = Sources.connect_rss(user, "https://ornek.blogspot.com/")
    assert account.feed_url =~ "/feeds/posts/default"
    assert Sources.waiting_count(user.id) == 1
  after
    Application.delete_env(:e_any_panel, :sources_fetch_fun)
  end

  test "embed addresses are derived only for allowlisted public posts" do
    linkedin =
      EAnyPanel.Sources.Embed.detect(
        "https://www.linkedin.com/posts/ornek_activity-7080300564386889729-abcd"
      )

    assert linkedin.src ==
             "https://www.linkedin.com/embed/feed/update/urn:li:activity:7080300564386889729"

    assert EAnyPanel.Sources.Embed.allowed_src?(linkedin.src)

    instagram = EAnyPanel.Sources.Embed.detect("https://www.instagram.com/p/ABC123/")
    assert instagram.src == "https://www.instagram.com/p/ABC123/embed"

    x = EAnyPanel.Sources.Embed.detect("https://x.com/jack/status/20")
    assert x.src =~ "id=20"

    refute EAnyPanel.Sources.Embed.allowed_src?("https://evil.example/embed")
    assert EAnyPanel.Sources.Embed.detect("https://example.com/post") == nil
  end

  test "link import saves even when preview fails and rejects private urls" do
    user = user!()

    Application.put_env(:e_any_panel, :link_preview_fun, fn _url -> {:error, :fetch_failed} end)

    assert {:ok, item} = Sources.import_link(user, "https://www.linkedin.com/posts/ornek")
    assert item.source_kind == "linkedin"
    note = Hub.get!(user.id, item.hub_entry_id)
    assert note.body =~ "linkedin.com"
    assert note.visibility == "private"

    assert {:error, :invalid_url} = Sources.import_link(user, "http://127.0.0.1/secret")
  after
    Application.delete_env(:e_any_panel, :link_preview_fun)
  end

  test "instagram sync uses the official media payload and stays hidden" do
    user = user!()

    Application.put_env(:e_any_panel, EAnyPanel.Sources.Instagram,
      app_id: "id",
      app_secret: "secret"
    )

    Application.put_env(:e_any_panel, :instagram_request_fun, fn
      :post, "https://api.instagram.com/oauth/access_token", _ ->
        {:ok, %{"access_token" => "short"}}

      :get, "https://graph.instagram.com/access_token", _ ->
        {:ok, %{"access_token" => "long", "expires_in" => 5_183_944}}

      :get, "https://graph.instagram.com/v27.0/me/media", _ ->
        {:ok,
         %{
           "data" => [
             %{
               "id" => "1789",
               "caption" => "Stüdyo",
               "permalink" => "https://www.instagram.com/p/abc/",
               "media_type" => "IMAGE"
             }
           ]
         }}

      _, _, _ ->
        {:error, :instagram_failed}
    end)

    assert {:ok, _} = Sources.connect_instagram(user, "code", "https://notingen.com/donus")
    assert Sources.waiting_count(user.id) == 1
    [item] = Sources.waiting(user.id)
    assert item.source_url =~ "instagram.com"
    assert Hub.get!(user.id, item.hub_entry_id).visibility == "private"
  after
    Application.delete_env(:e_any_panel, :instagram_request_fun)
    Application.delete_env(:e_any_panel, EAnyPanel.Sources.Instagram)
  end

  test "missing source item is marked deleted and the note remains" do
    user = user!()

    Application.put_env(:e_any_panel, :sources_fetch_fun, fn _url ->
      {:ok, rss_xml("kalici", "Kalici")}
    end)

    assert {:ok, account} = Sources.connect_rss(user, "https://example.com/rss.xml")

    Application.put_env(:e_any_panel, :sources_fetch_fun, fn _url ->
      {:ok, "<rss><channel><title>Bos</title></channel></rss>"}
    end)

    assert {:ok, _} = Sources.sync_account(user.id, account.id)
    [item] = Sources.waiting(user.id)
    assert item.source_deleted
    assert Hub.get(user.id, item.hub_entry_id)
  after
    Application.delete_env(:e_any_panel, :sources_fetch_fun)
  end
end
