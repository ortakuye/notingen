defmodule EAnyPanelWeb.ApkDownloadTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, DesktopReleases, MobileReleases}

  setup do
    user =
      Accounts.create_user!(%{
        email: "apk#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    android = MobileReleases.android_latest()
    File.mkdir_p!(MobileReleases.releases_dir())
    src = Path.expand("/opt/cursor/artifacts/notingen-online.eany.notingen-v0.1.0.apk")
    dest = MobileReleases.android_apk_path(android)

    if File.regular?(src) do
      File.cp!(src, dest)
    else
      File.write!(dest, :crypto.strong_rand_bytes(64))
    end

    windows = DesktopReleases.windows_latest()
    File.mkdir_p!(DesktopReleases.releases_dir())
    win_dest = DesktopReleases.windows_installer_path(windows)
    File.write!(win_dest, :crypto.strong_rand_bytes(128))

    %{user: user, android: android, windows: windows, dest: dest, win_dest: win_dest}
  end

  test "download page reachable from Daha", %{conn: conn, user: user} do
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#more-apk", "Download app")
    assert has_element?(home, "#header-search")
    assert has_element?(home, "#header-logout")
    assert has_element?(home, "#header-logout-btn", "Log out")
    assert has_element?(home, "#more-logout", "Log out")
    assert has_element?(home, "#more-logout-top", "Log out")
    assert has_element?(home, "#desktop-logout", "Log out")
    refute has_element?(home, "#apk-download-card")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/indir")
    assert has_element?(view, "#apk-download-page")
    assert has_element?(view, "#android-download-card")
    assert has_element?(view, "#apk-sha256")
    assert has_element?(view, "#apk-download-btn")
    assert has_element?(view, "#windows-paused")
    refute has_element?(view, "#windows-download-card")
    refute has_element?(view, "#windows-download-btn")
    assert has_element?(view, "#ios-note")
  end

  test "apk GET serves attachment headers for admin", %{conn: conn, user: user, android: android} do
    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> get(~p"/admin/notingen/apk")

    assert conn.status == 200

    assert get_resp_header(conn, "content-type") |> hd() =~
             "application/vnd.android.package-archive"

    assert get_resp_header(conn, "content-disposition") |> hd() =~ android.filename
    assert get_resp_header(conn, "content-length") != []
  end

  test "windows GET serves attachment headers for admin", %{
    conn: conn,
    user: user,
    windows: windows
  } do
    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> get(~p"/admin/notingen/windows")

    assert conn.status == 200
    assert get_resp_header(conn, "content-disposition") |> hd() =~ windows.filename
    assert get_resp_header(conn, "content-length") != []
    assert get_resp_header(conn, "x-notingen-windows-version") == [windows.version]
  end

  test "missing APK shows fallback and optional release URL", %{
    user: user,
    dest: dest
  } do
    File.rm(dest)

    conn_live =
      build_conn()
      |> Plug.Test.init_test_session(%{user_id: user.id})

    {:ok, view, _} = live(conn_live, ~p"/admin/notingen/indir")
    assert has_element?(view, "#apk-missing")
    refute has_element?(view, "#apk-download-btn")

    missing =
      build_conn()
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> get(~p"/admin/notingen/apk")

    assert missing.status == 404
    assert missing.resp_body =~ "APK"

    System.put_env("NOTINGEN_APK_URL", "https://releases.example/NOTINGEN.apk")

    try do
      {:ok, view, _} =
        live(
          build_conn() |> Plug.Test.init_test_session(%{user_id: user.id}),
          ~p"/admin/notingen/indir"
        )

      assert has_element?(view, "#apk-download-btn")
      assert has_element?(view, "#apk-release-fallback")

      redirected =
        build_conn()
        |> Plug.Test.init_test_session(%{user_id: user.id})
        |> get(~p"/admin/notingen/apk")

      assert redirected_to(redirected) == "https://releases.example/NOTINGEN.apk"
    after
      System.delete_env("NOTINGEN_APK_URL")
    end
  end

  test "logout clears session and redirects to home", %{conn: conn, user: user} do
    conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> delete(~p"/logout")

    assert redirected_to(conn) == "/"
    refute get_session(conn, :user_id)
  end
end
