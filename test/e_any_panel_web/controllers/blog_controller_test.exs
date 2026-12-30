defmodule EAnyPanelWeb.BlogControllerTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, Blog, Hub}

  defp setup_blog(handle) do
    user =
      Accounts.create_user!(%{
        email: "bloghttp#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, site} = Blog.activate(user, handle)

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Acik yazi",
        "body" => "Merhaba blog",
        "status" => "open"
      })

    {:ok, post} = Blog.publish(user, note.id)
    %{user: user, site: site, note: note, post: post}
  end

  test "path and subdomain serve the same published note", %{conn: conn} do
    %{site: site, post: post} = setup_blog("yol#{System.unique_integer([:positive])}")

    conn = get(conn, "/#{site.handle}")
    assert html_response(conn, 200) =~ "Acik yazi"
    assert html_response(conn, 200) =~ "Bildir"
    assert html_response(conn, 200) =~ ~s(lang="tr")
    refute html_response(conn, 200) =~ ">All<"
    assert html_response(conn, 200) =~ ~s(rel="canonical")

    conn = get(build_conn(), "/#{site.handle}/#{post.slug}")
    body = html_response(conn, 200)
    assert body =~ "Merhaba blog"
    assert body =~ Blog.canonical_post(site, post)

    conn =
      build_conn()
      |> Map.put(:host, "#{site.handle}.notingen.com")
      |> get("/")

    assert html_response(conn, 200) =~ "Acik yazi"

    conn =
      build_conn()
      |> Map.put(:host, "#{site.handle}.notingen.com")
      |> get("/#{post.slug}")

    assert html_response(conn, 200) =~ "Merhaba blog"
  end

  test "unpublished and private notes are not public", %{conn: conn} do
    %{user: user, site: site, note: note, post: post} =
      setup_blog("gizli#{System.unique_integer([:positive])}")

    {:ok, private} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Sakli",
        "body" => "gorunmesin",
        "status" => "open"
      })

    conn = get(conn, "/#{site.handle}/sakli")
    assert response(conn, 404)

    {:ok, _} = Blog.unpublish(user, note.id)
    conn = get(build_conn(), "/#{site.handle}/#{post.slug}")
    assert response(conn, 404)
    conn = get(build_conn(), "/#{site.handle}")
    refute html_response(conn, 200) =~ "gorunmesin"
    _ = private
  end

  test "blog subdomain does not serve the panel", %{conn: conn} do
    %{site: site} = setup_blog("alan#{System.unique_integer([:positive])}")

    conn =
      conn
      |> Map.put(:host, "#{site.handle}.notingen.com")
      |> get("/admin/notingen")

    assert response(conn, 404)

    conn =
      build_conn()
      |> Map.put(:host, "#{site.handle}.notingen.com")
      |> get("/login")

    assert response(conn, 404)
  end

  test "unknown notingen subdomain is 404", %{conn: conn} do
    conn = conn |> Map.put(:host, "yokboyle.notingen.com") |> get("/")
    assert response(conn, 404)
  end

  test "verified custom domain redirects to the canonical path", %{conn: conn} do
    %{user: user, site: site, post: post} =
      setup_blog("alanadi#{System.unique_integer([:positive])}")

    {:ok, pending} = Blog.set_custom_domain(user, "ornek-blog.test")
    token = pending.domain_token

    Application.put_env(:e_any_panel, :blog_dns_lookup, fn
      "_notingen-blog.ornek-blog.test", :txt -> ["notingen-blog-verify=#{token}"]
      _, _ -> ["ok"]
    end)

    {{:ok, _}, _} = Blog.check_custom_domain(user)

    conn =
      conn
      |> Map.put(:host, "ornek-blog.test")
      |> get("/#{post.slug}")

    assert redirected_to(conn, 302) == "https://notingen.com/#{site.handle}/#{post.slug}"
  after
    Application.delete_env(:e_any_panel, :blog_dns_lookup)
  end

  test "rss lists published posts only", %{conn: conn} do
    %{site: site} = setup_blog("besleme#{System.unique_integer([:positive])}")
    conn = get(conn, "/#{site.handle}/rss.xml")
    assert response(conn, 200) =~ "Acik yazi"
    assert conn.resp_body =~ "<rss"
  end

  test "reserved path is not captured as a blog", %{conn: conn} do
    conn = get(conn, "/login")
    assert html_response(conn, 200)
  end
end
