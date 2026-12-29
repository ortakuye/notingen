defmodule EAnyPanel.AkisRssTest do
  use ExUnit.Case, async: true

  alias EAnyPanel.Akis.Rss

  test "parses RSS items" do
    xml = """
    <?xml version="1.0"?>
    <rss version="2.0"><channel>
      <title>Demo Akış</title>
      <item>
        <title>Bir fikir</title>
        <link>https://example.com/a</link>
        <guid>https://example.com/a</guid>
        <description><![CDATA[Kısa <b>özet</b>]]></description>
        <pubDate>Tue, 22 Dec 2026 10:00:00 GMT</pubDate>
      </item>
    </channel></rss>
    """

    assert {:ok, parsed} = Rss.parse(xml)
    assert parsed.title == "Demo Akış"
    [item] = parsed.items
    assert item.title == "Bir fikir"
    assert item.url == "https://example.com/a"
    assert item.body =~ "Kısa"
    refute item.body =~ "<b>"
  end

  test "parses Atom entries" do
    xml = """
    <?xml version="1.0"?>
    <feed xmlns="http://www.w3.org/2005/Atom">
      <title>Atom Demo</title>
      <entry>
        <title>Atom yazı</title>
        <link href="https://example.com/atom"/>
        <id>tag:example.com,2026:1</id>
        <summary>Atom özet</summary>
        <updated>2026-12-22T10:00:00Z</updated>
      </entry>
    </feed>
    """

    assert {:ok, parsed} = Rss.parse(xml)
    assert parsed.title == "Atom Demo"
    [item] = parsed.items
    assert item.url == "https://example.com/atom"
    assert item.guid == "tag:example.com,2026:1"
  end

  test "rejects empty or unknown payloads" do
    assert {:error, :empty} = Rss.parse("   ")
    assert {:error, :unknown_format} = Rss.parse("<html><body>nope</body></html>")
  end
end
