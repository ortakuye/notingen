defmodule EAnyPanelWeb.HubNotesApiTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens}

  setup do
    user =
      Accounts.create_user!(%{
        email: "hubapi#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _token, raw} = ApiTokens.create(user.id, %{name: "cli", scopes: "cards,write"})
    %{user: user, token: raw}
  end

  test "hub notes CRUD, search, hashtags, and isolation", %{conn: conn, token: token, user: user} do
    created =
      conn
      |> auth(token)
      |> json_post("/api/hub/notes", %{
        title: "Fikir",
        body: "Ilk taslak #Fikri",
        tags: ""
      })
      |> json_response(201)

    assert created["note"]["title"] == "Fikir"
    assert created["note"]["tags"] =~ "Fikri"
    id = created["note"]["id"]

    listed =
      auth(build_conn(), token)
      |> get("/api/hub/notes?tag=Fikri")
      |> json_response(200)

    assert Enum.any?(listed["notes"], &(&1["id"] == id))

    shown =
      auth(build_conn(), token)
      |> get("/api/hub/notes/#{id}")
      |> json_response(200)

    assert shown["note"]["body"] =~ "Fikri"

    updated =
      auth(build_conn(), token)
      |> json_patch("/api/hub/notes/#{id}", %{tags: "Fikri, SAP"})
      |> json_response(200)

    assert updated["note"]["tags"] =~ "SAP"

    tags =
      auth(build_conn(), token)
      |> get("/api/hub/hashtags")
      |> json_response(200)

    assert "Fikri" in tags["items"]

    other =
      Accounts.create_user!(%{
        email: "hubother#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _t, other_raw} = ApiTokens.create(other.id, %{name: "other"})

    assert json_response(get(auth(build_conn(), other_raw), "/api/hub/notes/#{id}"), 404)
    assert user.id
  end

  test "hub notes require bearer", %{conn: conn} do
    assert json_response(get(conn, "/api/hub/notes"), 401)["error"] == "unauthorized"
  end

  defp auth(conn, token), do: put_req_header(conn, "authorization", "Bearer " <> token)

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end

  defp json_patch(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> patch(path, Jason.encode!(body))
  end
end
