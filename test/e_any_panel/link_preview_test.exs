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

  test "reads og image and extracts urls from text" do
    html = """
    <html><head>
    <meta property="og:title" content="Demo">
    <meta property="og:image" content="https://cdn.example.com/cover.jpg">
    <link rel="icon" href="https://cdn.example.com/favicon.ico">
    </head></html>
    """

    parsed = LinkPreview.parse(html)
    assert parsed.image_url == "https://cdn.example.com/cover.jpg"
    assert parsed.favicon_url == "https://cdn.example.com/favicon.ico"

    assert ["https://a.example/x", "https://b.example/y"] ==
             LinkPreview.extract_urls("see https://a.example/x and https://b.example/y.")
  end

  test "IP hosts use title letter and title-derived accent" do
    assert "D" ==
             LinkPreview.initial_for_card("Dozzle", "100.98.86.15", "http://100.98.86.15:8080")

    refute LinkPreview.initial_for_card(nil, "100.98.86.15", "http://100.98.86.15") == "1"

    a = LinkPreview.accent_for_card("Dozzle", "100.98.86.15", "http://100.98.86.15")
    # Title drives the seed — same title keeps color even if IP changes.
    assert a == LinkPreview.accent_for_card("Dozzle", "1.2.3.4", "http://1.2.3.4")
    assert is_binary(a) and String.starts_with?(a, "oklch(")
  end

  test "blocks private and non-http urls" do
    assert {:error, :blocked_url} = HttpGuard.validate_url("http://127.0.0.1/secret")
    assert {:error, :blocked_url} = HttpGuard.validate_url("http://169.254.169.254/latest")
    assert {:error, :blocked_url} = HttpGuard.validate_url("http://10.1.1.1/")
    assert {:error, :blocked_url} = HttpGuard.validate_url("javascript:alert(1)")
    assert {:ok, "https://example.com/a"} = HttpGuard.validate_url("https://example.com/a#frag")
  end
end
