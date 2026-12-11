defmodule EAnyPanelWeb.TestWizardLiveTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias EAnyPanel.{Accounts, TestWizards}

  defp user! do
    Accounts.create_user!(%{
      email: "wizlv#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "banner on notes home and wizard flow records pass", %{conn: conn} do
    user = user!()
    wizard = TestWizards.current_wizard()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})

    {:ok, home, _} = live(conn, ~p"/admin/notingen")
    assert has_element?(home, "#wizard-banner")
    assert has_element?(home, "#wizard-banner-start")

    {:ok, view, _} = live(conn, ~p"/admin/notingen/deneme/#{wizard.version}")
    assert has_element?(view, "#wizard-home")
    assert has_element?(view, "#wizard-start")
    assert has_element?(view, "#wizard-results")

    view |> element("#wizard-start") |> render_click()
    assert has_element?(view, "#wizard-step")
    assert has_element?(view, "#wizard-open-target")
    assert has_element?(view, "#wizard-pass")
    assert has_element?(view, "#wizard-fail")

    view |> element("#wizard-pass") |> render_click()
    progress = TestWizards.progress(user.id, wizard)
    assert progress.answered >= 1
  end
end
