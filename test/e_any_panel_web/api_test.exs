defmodule EAnyPanelWeb.ApiTest do
  use EAnyPanelWeb.ConnCase, async: false

  alias EAnyPanel.{Accounts, ApiTokens, Documents}

  setup do
    user = user("owner")
    other = user("other")
    {:ok, _token, raw} = ApiTokens.create(user.id, %{name: "Asistan"})
    {:ok, user: user, other: other, token: raw}
  end

  test "rejects missing and unknown tokens", %{conn: conn} do
    assert json_response(get(conn, "/api/notes"), 401)["error"] == "unauthorized"

    conn = put_req_header(conn, "authorization", "Bearer eany_missing")
    assert json_response(get(conn, "/api/notes"), 401)
  end

  test "creates and reads the caller's notes only", %{
    conn: conn,
    user: user,
    other: other,
    token: token
  } do
    conn = auth(conn, token)

    created =
      conn
      |> json_post("/api/notes", %{
        title: "Sunucu",
        body: "root şifresi yok",
        folder: "ops",
        kind: "markdown"
      })
      |> json_response(201)

    assert created["note"]["title"] == "Sunucu"
    id = created["note"]["id"]

    assert json_response(get(auth(build_conn(), token), "/api/notes/#{id}"), 200)["note"]["body"] =~
             "root"

    {:ok, _token, other_raw} = ApiTokens.create(other.id, %{name: "Başka"})
    other_conn = auth(build_conn(), other_raw)
    assert json_response(get(other_conn, "/api/notes/#{id}"), 404)
    assert Documents.get(user.id, id)
  end

  test "creates links, reminders, shopping items and tracked prices", %{conn: conn, token: token} do
    conn = auth(conn, token)

    due =
      DateTime.utc_now()
      |> DateTime.add(3600, :second)
      |> DateTime.truncate(:second)
      |> DateTime.to_iso8601()

    assert json_response(
             json_post(conn, "/api/links", %{
               url: "https://example.com/docs",
               title: "Belgeler",
               tags: "iş"
             }),
             201
           )["link"]["title"] == "Belgeler"

    assert json_response(get(auth(build_conn(), token), "/api/links"), 200)["links"]
           |> Enum.any?(&(&1["title"] == "Belgeler"))

    assert json_response(
             json_post(auth(build_conn(), token), "/api/reminders", %{
               title: "Ara",
               due_at: due,
               recurrence: "none"
             }),
             201
           )["reminder"]["title"] == "Ara"

    item =
      json_post(auth(build_conn(), token), "/api/shopping_items", %{
        list: "Market",
        name: "Ekmek",
        quantity: "3"
      })
      |> json_response(201)

    assert item["shopping_item"]["quantity"] == "3"
    assert item["shopping_item"]["list"] == "Market"

    price =
      json_post(auth(build_conn(), token), "/api/prices", %{
        url: "https://shop.example/item",
        title: "Ürün",
        target_price: "20",
        currency: "TRY"
      })
      |> json_response(201)

    Application.put_env(:e_any_panel, :price_fetch_fun, fn _url ->
      {:ok,
       ~s(<meta property="product:price:amount" content="9.50"><meta property="product:price:currency" content="TRY">)}
    end)

    on_exit(fn -> Application.delete_env(:e_any_panel, :price_fetch_fun) end)

    checked =
      json_response(
        post(auth(build_conn(), token), "/api/prices/#{price["price"]["id"]}/check"),
        200
      )

    assert checked["price"]["price_drop"]
    assert checked["price"]["last_price"] == "9.50"
  end

  defp auth(conn, token) do
    put_req_header(conn, "authorization", "Bearer " <> token)
  end

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end

  defp user(prefix) do
    Accounts.create_user!(%{
      email: "#{prefix}#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end
end
