defmodule EAnyPanel.Integrations.OneNoteTest do
  use ExUnit.Case, async: true
  alias EAnyPanel.Integrations.OneNote

  test "html_preview strips tags and truncates" do
    html = "<html><body><h1>Gratis</h1><p>GRA-20261203-001 &amp; test</p></body></html>"
    assert OneNote.html_preview(html) == "Gratis GRA-20261203-001 & test"
    assert String.length(OneNote.html_preview(String.duplicate("a", 1000), 50)) == 50
  end

  test "default_probe_pages covers Köksan Gratis Mata" do
    names = Enum.map(OneNote.default_probe_pages(), & &1.name)
    assert names == ["Köksan", "Gratis", "Mata"]
  end

  test "list_notebooks returns value list via injected http" do
    http = fn opts ->
      assert opts[:method] == :get
      assert String.contains?(opts[:url], "/me/onenote/notebooks")
      assert opts[:auth] == {:bearer, "tok"}

      {:ok,
       %{
         status: 200,
         body: Jason.encode!(%{"value" => [%{"id" => "1", "displayName" => "NOTINGEN"}]})
       }}
    end

    assert {:ok, [%{"displayName" => "NOTINGEN"}]} = OneNote.list_notebooks("tok", http: http)
  end

  test "get_page_content returns html body" do
    http = fn opts ->
      assert String.contains?(opts[:url], "/pages/page-1/content")
      {:ok, %{status: 200, body: "<p>hello</p>"}}
    end

    assert {:ok, "<p>hello</p>"} = OneNote.get_page_content("tok", "page-1", http: http)
  end

  test "resolve_token reports not_configured without credentials" do
    old = Application.get_env(:e_any_panel, OneNote, [])

    on_exit(fn ->
      Application.put_env(:e_any_panel, OneNote, old)
      System.delete_env("MICROSOFT_GRAPH_ACCESS_TOKEN")
      System.delete_env("MICROSOFT_GRAPH_CLIENT_ID")
    end)

    Application.put_env(:e_any_panel, OneNote, [])
    System.delete_env("MICROSOFT_GRAPH_ACCESS_TOKEN")
    System.delete_env("MICROSOFT_GRAPH_CLIENT_ID")

    assert {:error, :not_configured} = OneNote.resolve_token()
  end

  test "resolve_token uses explicit token option" do
    assert {:ok, "abc"} = OneNote.resolve_token(token: "abc")
  end
end
