defmodule EAnyPanelWeb.PageControllerTest do
  use EAnyPanelWeb.ConnCase

  test "GET / renders the NOTINGEN landing with slogan and downloads", %{conn: conn} do
    conn = get(conn, ~p"/")
    html = html_response(conn, 200)

    assert html =~ "NOTINGEN matters"
    assert html =~ ~s(id="home-enter-panel")
    assert html =~ "Panele gir"
    refute html =~ "Şifresiz"
    assert html =~ "github.com/ortakuye"
    refute html =~ ~s(id="home-download-windows")
    assert html =~ ~s(id="home-download-android")
    assert html =~ "Android indir"
    assert html =~ ~s(name="description")
    assert html =~ "NOTINGEN matters. Kişisel ve profesyonel"
  end

  test "GET / with logged-in user redirects to NOTINGEN hub", %{conn: conn} do
    user =
      EAnyPanel.Accounts.create_user!(%{
        email: "landing@e-any.online",
        password: "SuperSecret123!"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    conn = get(conn, "/")
    assert redirected_to(conn) == "/admin/notingen"
  end
end
