defmodule EAnyPanelWeb.ActivitiesLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  alias EAnyPanel.{Accounts, Hub}

  defp admin_conn(conn) do
    admin =
      Accounts.create_user!(%{
        email: "act#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "admin"
      })

    {Plug.Test.init_test_session(conn, %{user_id: admin.id}), admin}
  end

  test "Bugün screen lists totals and saves ticket activity", %{conn: conn} do
    {conn, admin} = admin_conn(conn)
    {:ok, view, html} = live(conn, ~p"/admin/notingen/isler")

    assert html =~ "Bugün"
    refute has_element?(view, "#activity-form")
    assert has_element?(view, "#quick-activity-form")
    assert has_element?(view, "#today-summary")
    assert has_element?(view, "#toggle-activity-form")

    view |> element("#toggle-activity-form") |> render_click()
    assert has_element?(view, "#activity-form")

    view
    |> form("#activity-form", %{
      activity: %{
        category: "Köksan",
        title: "IFRS düzeltme",
        ticket_no: "4512",
        transport_no: "KOKK900123",
        sap_module: "FI",
        work_date: Date.to_iso8601(Date.utc_today()),
        minutes: "90",
        status: "open",
        billable: "true",
        body: "QAS kontrol"
      }
    })
    |> render_submit()

    html = render(view)
    assert html =~ "IFRS düzeltme"
    assert html =~ "4512"
    assert html =~ "Köksan"

    assert [%{ticket_no: "4512", minutes: 90, category: "Köksan"}] =
             Hub.list(admin.id, "activity", "4512", "")
  end

  test "quick line creates activity with minutes and ticket", %{conn: conn} do
    {conn, admin} = admin_conn(conn)
    {:ok, view, _html} = live(conn, ~p"/admin/notingen/isler")

    view
    |> form("#quick-activity-form", %{
      quick: %{line: "2 saat, Köksan, QAS, talep 4512 FI"}
    })
    |> render_submit()

    [row] = Hub.list(admin.id, "activity", "4512", "")
    assert row.minutes == 120
    assert row.ticket_no == "4512"
    assert row.category == "Köksan"
    assert row.sap_module == "FI"
    assert has_element?(view, "#open-ticket-#{row.id}")
  end

  test "viewer cannot open Bugün", %{conn: conn} do
    viewer =
      Accounts.create_user!(%{
        email: "viewer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: viewer.id})

    assert {:error, {:redirect, %{to: "/admin/dashboard"}}} =
             live(conn, ~p"/admin/notingen/isler")
  end
end
