defmodule EAnyPanel.BlogMediaMarkupTest do
  use ExUnit.Case, async: true

  alias EAnyPanel.Blog.Html

  test "excerpt and public html hide notingen-media tokens" do
    body = "Merhaba\n\n![foto](notingen-media:abc123)"
    excerpt = Html.excerpt(body, [%{"kind" => "photo"}])
    refute excerpt =~ "notingen-media"
    assert excerpt =~ "Merhaba"

    html = Html.render(body, ["abc123"])
    refute html =~ "notingen-media"
    refute html =~ "![foto]"

    old = "<p>Merhaba</p><p>![foto](notingen-media:abc123)</p>"
    scrubbed = Html.scrub_public_html(old, ["abc123"])
    refute scrubbed =~ "notingen-media"
  end
end
