defmodule EAnyPanelWeb.ActivitiesLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  alias EAnyPanel.{Accounts, Hub, LocalTime}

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
    assert has_element?(view, "#today-date-button")
    assert has_element?(view, "#scope-view-day")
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
        work_date: Date.to_iso8601(LocalTime.today()),
        hours: "1.5",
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

  test "date click opens day picker and month scope", %{conn: conn} do
    {conn, _admin} = admin_conn(conn)
    {:ok, view, _html} = live(conn, ~p"/admin/notingen/isler")

    refute has_element?(view, "#day-picker-panel")
    view |> element("#today-date-button") |> render_click()
    assert has_element?(view, "#day-picker-panel")
    assert has_element?(view, "#day-picker-grid")

    view |> element("#scope-view-month") |> render_click()
    assert has_element?(view, "#day-picker-panel")
    html = render(view)
    assert html =~ "Ay ·"

    view |> element("#scope-view-day") |> render_click()
    view |> element("#close-day-picker") |> render_click()
    refute has_element?(view, "#day-picker-panel")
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

  test "1 gün equals 8 hours in quick line and form", %{conn: conn} do
    {conn, admin} = admin_conn(conn)
    {:ok, view, html} = live(conn, ~p"/admin/notingen/isler")
    assert html =~ "8 saat = 1 gün"

    view
    |> form("#quick-activity-form", %{
      quick: %{line: "1 gün, Köksan, talep 9001 FI"}
    })
    |> render_submit()

    [row] = Hub.list(admin.id, "activity", "9001", "")
    assert row.minutes == 480

    view |> element("#toggle-activity-form") |> render_click()

    view
    |> form("#activity-form", %{
      activity: %{
        category: "Köksan",
        title: "Tam gün",
        ticket_no: "9002",
        work_date: Date.to_iso8601(LocalTime.today()),
        hours: "1g",
        status: "done",
        billable: "true"
      }
    })
    |> render_submit()

    [row2] = Hub.list(admin.id, "activity", "9002", "")
    assert row2.minutes == 480
  end

  test "viewer can open their own Bugün", %{conn: conn} do
    viewer =
      Accounts.create_user!(%{
        email: "viewer#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: viewer.id})
    assert {:ok, view, _html} = live(conn, ~p"/admin/notingen/isler")
    assert has_element?(view, "#today-summary")
  end
end
