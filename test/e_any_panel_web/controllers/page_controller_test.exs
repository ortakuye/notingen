defmodule EAnyPanelWeb.PageControllerTest do
  use EAnyPanelWeb.ConnCase

  test "GET / renders the NOTINGEN landing with slogan and downloads", %{conn: conn} do
    conn = get(conn, ~p"/")
    html = html_response(conn, 200)

    assert html =~ "NOTINGEN matters"
    assert html =~ ~s(id="landing-slogan-matters")
    assert html =~ "Our motto"
    assert html =~ ~s(id="landing-signal-merry")
    assert html =~ "Merry Notes"
    assert html =~ "Shared notes"
    assert html =~ ~s(id="landing-signal-notstradamus")
    assert html =~ "Notstradamus"
    assert html =~ "Note tomorrow today"
    assert html =~ ~s(id="landing-signal-notella")
    assert html =~ "Notella"
    assert html =~ "Spread notes here"
    assert html =~ ~s(id="home-enter-panel")
    assert html =~ "Enter panel"
    assert html =~ "under your control"
    refute html =~ "Elon Musk"
    refute html =~ "Elin Musk"
    assert html =~ ~s(id="landing-locale")
    refute html =~ "Şifresiz"
    assert html =~ "github.com/ortakuye"
    refute html =~ ~s(id="home-download-windows")
    assert html =~ ~s(id="home-download-android")
    assert html =~ "Download Android"
    assert html =~ ~s(name="description")
    assert html =~ "NOTINGEN matters. Personal and professional"
    assert html =~ ~s(lang="en")
  end

  test "GET /locale/tr switches session language", %{conn: conn} do
    conn = get(conn, ~p"/locale/tr?to=/")
    assert redirected_to(conn) == "/"
    assert get_session(conn, :locale) == "tr"

    conn = get(recycle(conn), ~p"/")
    html = html_response(conn, 200)
    assert html =~ "Panele gir"
    assert html =~ "Android indir"
    assert html =~ "Elin Musk"
    assert html =~ "Notstradamus"
    assert html =~ "Yarını bugünden not al"
    assert html =~ "Notella"
    assert html =~ "ekmeğe değil"
    refute html =~ "not on toast"
    assert html =~ ~s(lang="tr")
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
