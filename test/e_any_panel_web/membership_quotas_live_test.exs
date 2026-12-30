defmodule EAnyPanelWeb.MembershipQuotasLiveTest do
  use EAnyPanelWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, MembershipQuotas}

  defp user! do
    Accounts.create_user!(%{
      email: "qlive#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "quota page shows providers, empty remaining, and official limits", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/kotalar")

    assert has_element?(view, "#quota-home")
    assert has_element?(view, "#desktop-nav-quotas", "Üyelik kotaları")
    assert has_element?(view, "#quota-provider-cursor")
    assert has_element?(view, "#quota-provider-chatgpt")
    assert has_element?(view, "#quota-provider-antigravity")
    assert has_element?(view, "#quota-remaining-cursor-included", "Kalan kota girilmedi")
    assert has_element?(view, "#quota-auto-detail-chatgpt")
    refute has_element?(view, "#quota-alert")
  end

  test "manual update writes remaining, reset, source, and timezone", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/kotalar")

    view |> element("#quota-edit-chatgpt-weekly") |> render_click()
    assert has_element?(view, "#quota-form-chatgpt-weekly")

    view
    |> form("#quota-form-chatgpt-weekly",
      quota: %{
        remaining_percent: "33",
        remaining_amount: "",
        remaining_unit: "percent",
        resets_at: "2026-12-25T09:30",
        timezone: "Europe/Istanbul",
        notes: "Usage ekranı"
      }
    )
    |> render_submit()

    assert has_element?(view, "#quota-remaining-chatgpt-weekly", "33")
    assert has_element?(view, "#quota-source-chatgpt-weekly", "Elle kayıt")
    assert has_element?(view, "#quota-tz-chatgpt-weekly", "Europe/Istanbul")
    assert has_element?(view, "#quota-reset-chatgpt-weekly", "Europe/Istanbul")
  end

  test "refresh reports unsupported automatic sources", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, view, _} = live(conn, ~p"/admin/notingen/kotalar")

    view |> element("#quota-refresh") |> render_click()

    assert has_element?(view, "#quota-auto-cursor", "Otomatik yok")
    assert has_element?(view, "#quota-auto-chatgpt", "Otomatik yok")
    assert has_element?(view, "#quota-auto-antigravity", "Kaynak yok")
    assert has_element?(view, "#quota-remaining-cursor-included", "Kalan kota girilmedi")
  end

  test "inbox highlights approaching membership reset", %{conn: conn} do
    user = user!()
    soon = DateTime.utc_now() |> DateTime.add(3 * 60 * 60, :second) |> DateTime.truncate(:second)

    {:ok, _} =
      MembershipQuotas.save_manual(user.id, "cursor", "included", %{
        "remaining_percent" => "20",
        "resets_at" => EAnyPanel.LocalTime.to_istanbul_input(soon),
        "timezone" => "Europe/Istanbul"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, inbox, _} = live(conn, ~p"/admin/notingen/gelen")
    assert has_element?(inbox, "#quota-reset-strip")

    {:ok, quotas, _} = live(conn, ~p"/admin/notingen/kotalar")
    assert has_element?(quotas, "#quota-alert")
  end

  test "notes home stays free of quota chrome", %{conn: conn} do
    user = user!()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    {:ok, home, _html} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#notes-home")
    refute has_element?(home, "#quota-home")
    refute has_element?(home, "#quota-alert")
    refute has_element?(home, "#quota-reset-strip")
  end
end
