defmodule EAnyPanel.DocumentsTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.{Accounts, Documents, Repo}
  alias EAnyPanel.Documents.{Markdown, Mirror, Tsv}

  test "markdown escapes html and renders headings" do
    html = Markdown.to_html("# Panel\n\n<script>alert(1)</script>\n\n[site](https://example.com)")
    assert html =~ "<h1>Panel</h1>"
    assert html =~ "&lt;script&gt;"
    refute html =~ "<script>"
    assert html =~ "https://example.com"
  end

  test "tsv renders a table without rewriting the source" do
    body = "ad\tdeger\npanel\t4000\n"
    html = Tsv.to_html(body)
    assert html =~ "<th>ad</th>"
    assert html =~ "<td>4000</td>"
    assert Tsv.rows(body) == [["ad", "deger"], ["panel", "4000"]]
  end

  test "save writes an encrypted row and a lossless file" do
    user = user()

    {:ok, doc} =
      Documents.save(user.id, nil, %{
        "title" => "Panel",
        "folder" => "sunucu",
        "kind" => "markdown",
        "body" => "# Panel\n"
      })

    assert doc.relative_path =~ "sunucu/"
    assert File.read!(Mirror.safe_join!(user.id, doc.relative_path)) == "# Panel\n"

    encrypted =
      Repo.query!("SELECT body FROM file_documents WHERE id = $1", [doc.id]).rows |> hd() |> hd()

    refute encrypted =~ "Panel"

    other = user()
    assert Documents.list(other.id) == []
    assert Documents.get(other.id, doc.id) == nil
  end

  test "import updates when the mirror file changes and rejects traversal" do
    user = user()
    {:ok, doc} = Documents.save(user.id, nil, %{title: "Not", kind: "markdown", body: "eski"})
    File.write!(Mirror.safe_join!(user.id, doc.relative_path), "yeni metin")

    result = Documents.import_tree(user.id)
    assert result.updated == 1
    assert Documents.get!(user.id, doc.id).body == "yeni metin"

    assert {:error, changeset} =
             Documents.save(user.id, nil, %{
               title: "Kotu",
               folder: "../etc",
               kind: "markdown",
               body: "x"
             })

    assert %{folder: [_ | _]} = errors_on(changeset)
  end

  defp user do
    Accounts.create_user!(%{
      email: "docs#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end
end
