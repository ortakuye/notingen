defmodule EAnyPanel.BookmarksHtmlTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.Panel

  @html """
  <!DOCTYPE NETSCAPE-Bookmark-file-1>
  <DL><p>
    <DT><H3>Sunucu</H3>
    <DL><p>
      <DT><A HREF="https://panel.example/a" TAGS="ssh,prod">Panel</A>
      <DD>bağlantı notu
    </DL><p>
    <DT><A HREF="javascript:alert(1)">Kotu</A>
  </DL><p>
  """

  test "imports folders and tags, skips unsafe urls, and exports them again" do
    result = Panel.import_bookmarks_html(@html)
    assert result.created == 1
    assert result.skipped == 1

    [bookmark] = Panel.list_bookmarks(q: "ssh")
    assert bookmark.title == "Panel"
    assert bookmark.folder == "Sunucu"
    assert bookmark.tags == "ssh, prod"
    assert bookmark.note == "bağlantı notu"

    again = Panel.import_bookmarks_html(@html)
    assert again.created == 0
    assert again.skipped == 2

    exported = Panel.export_bookmarks_html()
    assert exported =~ "https://panel.example/a"
    assert exported =~ "Sunucu"
    assert exported =~ "ssh, prod"
  end

  test "rejects a non-http bookmark url" do
    assert {:error, changeset} = Panel.create_bookmark(%{title: "X", url: "javascript:alert(1)"})
    assert %{url: [_ | _]} = errors_on(changeset)
  end
end
