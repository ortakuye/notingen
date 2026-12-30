defmodule EAnyPanel.BlogPublicMarksTest do
  use ExUnit.Case, async: true

  alias EAnyPanel.Blog.Html

  @drawing """
  ```notingen-cizim
  [{"c":"#1d4d3a","s":5,"p":[[10,10,1],[20,8,1]]}]
  ```
  """

  test "public html keeps highlight and drawing, drops margin note text" do
    body = """
    Tekrar[[kenar:k1]] baslik[[/kenar]]

    ==vurgu=={sari}

    #{@drawing}

    :::notingen-kenar
    k1\tgizli kenar
    :::
    """

    html = Html.render(body)
    assert html =~ "<mark"
    assert html =~ "note-drawing"
    refute html =~ "gizli kenar"
    refute html =~ "[[kenar"
    refute html =~ "notingen-cizim"
    refute html =~ "=="
    refute html =~ "{sari}"
  end

  test "excerpt and title omit mark syntax, drawing json and margin notes" do
    body = "==vurgu=={sari}\n\n" <> @drawing <> "\n\n:::notingen-kenar\nk1\tgizli kenar\n:::"
    excerpt = Html.excerpt(body, [])
    refute excerpt =~ "=="
    refute excerpt =~ "{sari}"
    refute excerpt =~ "notingen-cizim"
    refute excerpt =~ "gizli kenar"
    assert excerpt =~ "vurgu"

    assert Html.clean_public_title("Tekrar[[kenar:k1]] baslik[[/kenar]]") == "Tekrar baslik"
  end

  test "repeated first line equal to title is dropped at render time" do
    body = "Aynı başlık\n\nDevamı"
    assert Html.drop_repeated_title(body, "Aynı başlık") |> String.trim() == "Devamı"
    html = Html.drop_repeated_title_html("<p>Aynı başlık</p><p>Devamı</p>", "Aynı başlık")
    refute html =~ "Aynı başlık"
    assert html =~ "Devamı"
  end
end
