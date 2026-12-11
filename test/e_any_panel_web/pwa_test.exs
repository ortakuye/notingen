defmodule EAnyPanelWeb.PwaTest do
  use EAnyPanelWeb.ConnCase, async: true

  test "manifest and install icons are available before sign-in", %{conn: conn} do
    response = get(conn, "/manifest.webmanifest")
    assert response.status == 200
    manifest = Jason.decode!(response.resp_body)
    assert manifest["start_url"] == "/admin/notingen"
    assert manifest["display"] == "standalone"
    assert manifest["share_target"]["action"] == "/admin/links/save"
    assert manifest["share_target"]["params"]["url"] == "url"

    for icon <- manifest["icons"] do
      icon_response = get(build_conn(), icon["src"])
      assert icon_response.status == 200
      assert <<137, 80, 78, 71, _::binary>> = icon_response.resp_body
    end

    assert get(build_conn(), "/sw.js").status == 200
  end

  test "installation does not make notes public", %{conn: conn} do
    response = get(conn, "/admin/notingen")
    assert redirected_to(response) == "/login"
  end
end
