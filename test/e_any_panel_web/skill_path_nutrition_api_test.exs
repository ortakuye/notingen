defmodule EAnyPanelWeb.SkillPathNutritionApiTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens, Capabilities}

  setup do
    user =
      Accounts.create_user!(%{
        email: "nutriapi#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _token, raw} = ApiTokens.create(user.id, %{name: "cli", scopes: "cards,write"})
    %{user: user, token: raw}
  end

  test "nutrition REST stays closed while the module is off", %{conn: conn, token: token} do
    conn =
      conn
      |> auth(token)
      |> get("/api/skill_path/nutrition")

    assert json_response(conn, 403)["error"] == "capability_disabled"
  end

  test "nutrition REST returns tips and toggles the daily check", %{
    conn: conn,
    token: token,
    user: user
  } do
    {:ok, _} = Capabilities.enable(user.id, "skill_path")

    shown =
      conn
      |> auth(token)
      |> get("/api/skill_path/nutrition")
      |> json_response(200)

    assert shown["activity_slug"] == "futbol"
    assert shown["pack_id"] == "football"
    assert length(shown["categories"]) == 5
    assert shown["today"]["done_count"] == 0
    assert Enum.any?(shown["available_activities"], &(&1["activity_slug"] == "fitness"))
    refute Jason.encode!(shown) =~ "kalori"

    fitness =
      auth(build_conn(), token)
      |> get("/api/skill_path/nutrition?activity=fitness")
      |> json_response(200)

    assert fitness["activity_slug"] == "fitness"
    assert fitness["pack_id"] == "fitness"

    checked =
      auth(build_conn(), token)
      |> json_post("/api/skill_path/nutrition/check", %{item: "water", activity: "futbol"})
      |> json_response(200)

    assert checked["today"]["done_count"] == 1

    noted =
      auth(build_conn(), token)
      |> json_post("/api/skill_path/nutrition/note", %{note: "Suyumu ictim"})
      |> json_response(200)

    assert noted["note"]["tags"] =~ "Futbol"
  end

  test "MCP can read and toggle football nutrition", %{conn: conn, token: token, user: user} do
    {:ok, _} = Capabilities.enable(user.id, "skill_path")

    listed =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "tools/list",
        "params" => %{}
      })
      |> json_response(200)

    names = Enum.map(listed["result"]["tools"], & &1["name"])
    assert "skill_path_nutrition" in names
    assert "skill_path_nutrition_check" in names

    read =
      auth_mcp(token)
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 2,
        "method" => "tools/call",
        "params" => %{"name" => "skill_path_nutrition", "arguments" => %{}}
      })
      |> json_response(200)

    text = hd(read["result"]["content"])["text"]
    assert text =~ "antrenman-oncesi"
    refute text =~ "kalori"

    toggled =
      auth_mcp(token)
      |> post("/mcp", %{
        "jsonrpc" => "2.0",
        "id" => 3,
        "method" => "tools/call",
        "params" => %{
          "name" => "skill_path_nutrition_check",
          "arguments" => %{"item" => "produce"}
        }
      })
      |> json_response(200)

    assert hd(toggled["result"]["content"])["text"] =~ "produce"
  end

  defp auth(conn, token) do
    conn
    |> put_req_header("authorization", "Bearer #{token}")
    |> put_req_header("accept", "application/json")
  end

  defp auth_mcp(token) do
    build_conn()
    |> put_req_header("authorization", "Bearer #{token}")
    |> put_req_header("accept", "application/json")
  end

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end
end
