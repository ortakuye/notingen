defmodule EAnyPanel.NoteMarksPrivacyTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Blog, Hub}
  alias EAnyPanel.Blog.{Html, Plain}

  test "margin notes stay out of every public rendering" do
    body = """
    Görünen cümle [[kenar:k1]]işaret[[/kenar]] devam.

    :::notingen-kenar
    k1	Gizli kenar notu
    :::
    """

    public = Html.public_markdown(body)
    refute public =~ "Gizli kenar notu"
    refute public =~ "kenar:k1"
    refute Html.render(body) =~ "Gizli kenar notu"
    refute Html.excerpt(body, []) =~ "Gizli kenar notu"

    owner =
      Accounts.create_user!(%{
        email: "mark#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    {:ok, _} = Blog.activate(owner, "mark#{owner.id}")

    {:ok, note} =
      Hub.save(owner.id, nil, %{
        "kind" => "note",
        "title" => "İşaret",
        "body" => body,
        "status" => "open"
      })

    {:ok, post} = Blog.publish(owner, note.id)
    refute post.body_text =~ "Gizli kenar notu"
    refute post.body_html =~ "Gizli kenar notu"
    refute post.excerpt =~ "Gizli kenar notu"

    site = Blog.get_site_for_user(owner.id)
    plain = Plain.post(site, post, format: :text)
    refute plain =~ "Gizli kenar notu"

    exported = Blog.export(owner)
    refute Jason.encode!(exported) =~ "Gizli kenar notu"
  end
end
