defmodule EAnyPanelWeb.BotsLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.Accounts

  defp login(conn) do
    user =
      Accounts.create_user!(%{
        email: "bots#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_id, user.id)
  end

  test "botlar page shows copy targets and skill", %{conn: conn} do
    conn = login(conn)
    {:ok, view, _html} = live(conn, ~p"/admin/notingen/botlar")

    assert has_element?(view, "#bots-page")
    assert has_element?(view, "#copy-mcp-json")
    assert has_element?(view, "#mcp-config-json")
    assert has_element?(view, "#copy-cli-commands")
    assert has_element?(view, "#cli-commands")
    assert has_element?(view, "#copy-skill-md")
    assert has_element?(view, "#download-skill-md")
    assert has_element?(view, "#skill-preview")
    assert render(view) =~ "YOUR_NOTINGEN_TOKEN"
    assert render(view) =~ "hub_note_create"
    refute render(view) =~ "eany_"
  end

  test "skill raw and download routes", %{conn: conn} do
    raw = get(conn, "/skills/notingen/SKILL.md")
    assert raw.status == 200
    assert raw.resp_body =~ "hub_note_create"
    assert raw.resp_body =~ "YOUR_NOTINGEN_TOKEN"

    conn = login(build_conn())
    download = get(conn, "/admin/notingen/botlar/skill.md")
    assert download.status == 200
    assert get_resp_header(download, "content-disposition") |> hd() =~ "SKILL.md"
  end

  test "canonical and priv skill files stay identical" do
    root = File.read!("skills/notingen/SKILL.md")
    priv = File.read!("priv/skills/notingen/SKILL.md")
    assert root == priv
  end
end
