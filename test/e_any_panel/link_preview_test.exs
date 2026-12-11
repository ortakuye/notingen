defmodule EAnyPanel.LinkPreviewTest do
  use ExUnit.Case, async: true

  alias EAnyPanel.{HttpGuard, LinkPreview}

  test "reads open graph title and description" do
    html = """
    <html><head>
    <meta property="og:title" content="Panel &amp; NOTINGEN">
    <meta name="description" content="Sunucu notu">
    <title>Ignored</title>
    </head></html>
    """

    assert %{title: "Panel & NOTINGEN", description: "Sunucu notu"} = LinkPreview.parse(html)
  end

  test "blocks private and non-http urls" do
    assert {:error, :blocked_url} = HttpGuard.validate_url("http://127.0.0.1/secret")
    assert {:error, :blocked_url} = HttpGuard.validate_url("http://169.254.169.254/latest")
    assert {:error, :blocked_url} = HttpGuard.validate_url("http://10.1.1.1/")
    assert {:error, :blocked_url} = HttpGuard.validate_url("javascript:alert(1)")
    assert {:ok, "https://example.com/a"} = HttpGuard.validate_url("https://example.com/a#frag")
  end
end
