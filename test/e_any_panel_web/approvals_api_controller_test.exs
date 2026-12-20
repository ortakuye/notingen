defmodule EAnyPanelWeb.ApprovalsApiControllerTest do
  use EAnyPanelWeb.ConnCase, async: false
  alias EAnyPanel.{Accounts, ApiTokens, Capabilities}

  setup do
    user =
      Accounts.create_user!(%{
        email: "apiap#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {:ok, _token, raw} = ApiTokens.create(user.id, %{"name" => "erp", "scopes" => "write"})
    %{user: user, raw: raw}
  end

  test "POST /api/approvals requires auth and capability", %{conn: conn, raw: raw, user: user} do
    conn = post(conn, "/api/approvals", %{"title" => "X", "idempotency_key" => "a"})
    assert json_response(conn, 401)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/api/approvals", %{"title" => "X", "idempotency_key" => "a", "source" => "erp"})

    assert json_response(conn, 403)

    Capabilities.enable(user.id, "erp_webhooks")

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/api/approvals", %{
        "title" => "F110 koşusu",
        "idempotency_key" => "a",
        "source" => "erp",
        "required_approvals" => 1
      })

    assert %{"approval" => %{"id" => id, "status" => "pending"}} = json_response(conn, 201)

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> get("/api/approvals/#{id}")

    assert %{"approval" => %{"id" => ^id}} = json_response(conn, 200)
  end

  test "POST /api/approvals accepts SAP F110 metadata", %{raw: raw, user: user} do
    Capabilities.enable(user.id, "erp_webhooks")

    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw}")
      |> post("/api/approvals", %{
        "source" => "sap",
        "idempotency_key" => "sap-f110-api",
        "bukrs" => "1000",
        "laufd" => "20261220",
        "laufi" => "TEST1",
        "tcode" => "F110",
        "amount" => "10.00",
        "currency" => "TRY"
      })

    assert %{
             "approval" => %{
               "source" => "sap",
               "sap" => %{"bukrs" => "1000", "tcode" => "F110", "laufi" => "TEST1"}
             }
           } = json_response(conn, 201)
  end
end
