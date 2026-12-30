defmodule EAnyPanelWeb.PublishFlowTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  alias EAnyPanel.{Accounts, Blog, Hub}

  defp user! do
    Accounts.create_user!(%{
      email: "yayin#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "viewer"
    })
  end

  defp note!(user, body) do
    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Deneme yazısı",
        "body" => body,
        "status" => "open"
      })

    note
  end

  test "publish, update, unpublish, undo, and ownership", %{conn: conn} do
    owner = user!()
    other = user!()
    {:ok, _} = Blog.activate(owner, "yayinci#{System.unique_integer([:positive])}")
    note = note!(owner, "Merhaba blog")

    conn = Plug.Test.init_test_session(conn, %{user_id: owner.id})
    {:ok, view, _html} = live(conn, "/admin/notingen/n/#{note.id}")

    assert has_element?(view, "#note-publish-main", "Yayınla")
    view |> element("#note-publish-main") |> render_click()
    assert has_element?(view, "#publish-sheet")
    assert has_element?(view, "#publish-confirm")
    view |> element("#publish-confirm-form") |> render_submit(%{"title" => "Deneme yazısı"})
    assert has_element?(view, "#publish-share")
    assert Blog.published_post_for_note(owner.id, note.id)

    {:ok, _} =
      Hub.save(owner.id, note.id, %{
        "kind" => "note",
        "title" => "Deneme yazısı",
        "body" => "Yeni metin",
        "status" => "open",
        "expected_rev" => Hub.get(owner.id, note.id).rev
      })

    {:ok, view, _html} = live(conn, "/admin/notingen/n/#{note.id}")
    assert has_element?(view, "#note-publish-main", "Güncelle")
    view |> element("#note-publish-main") |> render_click()
    assert render(view) =~ "Güncellendi"

    view |> element("#note-publish-status") |> render_click()
    view |> element("#publish-unpublish") |> render_click()
    assert has_element?(view, "#publish-undo")
    refute Blog.published_post_for_note(owner.id, note.id)
    view |> element("#publish-undo") |> render_click()
    assert Blog.published_post_for_note(owner.id, note.id)

    other_conn = Plug.Test.init_test_session(build_conn(), %{user_id: other.id})

    assert {:error, {:live_redirect, _}} =
             live(other_conn, "/admin/notingen/n/#{note.id}")
  end

  test "empty note and missing blog address stay unpublished", %{conn: conn} do
    owner = user!()
    note = note!(owner, "")
    conn = Plug.Test.init_test_session(conn, %{user_id: owner.id})
    {:ok, view, _html} = live(conn, "/admin/notingen/n/#{note.id}")
    view |> element("#note-publish-main") |> render_click()

    assert has_element?(view, "#publish-address") or has_element?(view, "#publish-empty") or
             has_element?(view, "#publish-handle")

    refute Blog.published_post_for_note(owner.id, note.id)
  end
end
