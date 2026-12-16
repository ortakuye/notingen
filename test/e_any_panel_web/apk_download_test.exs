defmodule EAnyPanelWeb.ApkDownloadTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, MobileReleases}

  setup do
    user =
      Accounts.create_user!(%{
        email: "apk#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    meta = MobileReleases.android_latest()
    File.mkdir_p!(MobileReleases.releases_dir())
    src = Path.expand("/opt/cursor/artifacts/notingen-online.eany.notingen-v0.1.0.apk")

    dest = MobileReleases.android_apk_path(meta)

    if File.regular?(src) do
      File.cp!(src, dest)
    else
      # Tiny placeholder with matching size not required for header tests if missing;
      # write a stub and skip sha check in unit path.
      File.write!(dest, :crypto.strong_rand_bytes(64))
    end

    %{user: user, meta: meta, dest: dest}
  end

  test "download page and home card", %{conn: conn, user: user} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#apk-download-card")
    assert has_element?(home, "#header-search")
    refute has_element?(home, "#header-logout")
    assert has_element?(home, "#more-logout", "Çıkış yap")
    assert has_element?(home, "#desktop-logout", "Çıkış yap")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/indir")
    assert has_element?(view, "#apk-download-page")
    assert has_element?(view, "#apk-sha256")
    assert has_element?(view, "#apk-download-btn")
  end

  test "apk GET serves attachment headers for admin", %{conn: conn, user: user, meta: meta} do
    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> get(~p"/admin/notingen/apk")

    assert conn.status == 200

    assert get_resp_header(conn, "content-type") |> hd() =~
             "application/vnd.android.package-archive"

    assert get_resp_header(conn, "content-disposition") |> hd() =~ meta.filename
    assert get_resp_header(conn, "content-length") != []
  end

  test "logout clears session and redirects to login", %{conn: conn, user: user} do
    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> delete(~p"/logout")

    assert redirected_to(conn) == "/login"
    refute get_session(conn, :user_id)
  end
end
