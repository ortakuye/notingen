defmodule EAnyPanel.TestWizardsTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, TestWizards}

  defp user! do
    Accounts.create_user!(%{
      email: "wiz#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "loads current N1-X2 wizard from priv JSON" do
    wizard = TestWizards.current_wizard()
    assert wizard
    assert wizard.version == "2026.12.12-n1-x2"
    assert length(wizard.steps) >= 10
    assert Enum.any?(wizard.steps, &(&1.id == "n1-approvals-audit"))
    assert Enum.any?(wizard.steps, &(&1.id == "x2-match-closed"))
  end

  test "saves pass/fail progress per user" do
    user = user!()
    wizard = TestWizards.current_wizard()
    step = List.first(wizard.steps)

    progress0 = TestWizards.progress(user.id, wizard)
    assert progress0.answered == 0
    refute progress0.complete?

    TestWizards.save_result!(user.id, wizard.version, step.id, "pass", "")
    progress1 = TestWizards.progress(user.id, wizard)
    assert progress1.answered == 1

    TestWizards.save_result!(user.id, wizard.version, step.id, "fail", "toolbar yok")
    [fail] = TestWizards.failed_results(user.id, wizard.version)
    assert fail.step_id == step.id
    assert fail.note == "toolbar yok"
  end
end
