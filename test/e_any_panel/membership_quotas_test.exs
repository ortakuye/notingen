defmodule EAnyPanel.MembershipQuotasTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, MembershipQuotas}
  alias EAnyPanel.MembershipQuotas.AntigravityCli

  defp user! do
    Accounts.create_user!(%{
      email: "quota#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  setup do
    previous = Application.get_env(:e_any_panel, AntigravityCli, [])

    on_exit(fn ->
      Application.put_env(:e_any_panel, AntigravityCli, previous)
    end)

    :ok
  end

  test "lists three providers without inventing remaining quota" do
    user = user!()
    providers = MembershipQuotas.list_for(user.id)

    assert Enum.map(providers, & &1.id) == ["cursor", "chatgpt", "antigravity"]

    Enum.each(providers, fn provider ->
      Enum.each(provider.windows, fn window ->
        refute window.remaining_known?
        assert window.remaining_label == "Kalan kota girilmedi"
        assert window.value_source == "none"
      end)
    end)
  end

  test "manual save stores remaining percent, reset, timezone, and source" do
    user = user!()

    assert {:ok, window} =
             MembershipQuotas.save_manual(user.id, "chatgpt", "weekly", %{
               "remaining_percent" => "42.5",
               "resets_at" => "2026-12-24T18:00",
               "timezone" => "Europe/Istanbul",
               "notes" => "Ayarlar ekranından"
             })

    assert window.remaining_percent == 42.5
    assert window.value_source == "manual"
    assert window.timezone == "Europe/Istanbul"
    assert window.resets_at

    [chatgpt] = Enum.filter(MembershipQuotas.list_for(user.id), &(&1.id == "chatgpt"))
    weekly = Enum.find(chatgpt.windows, &(&1.window_key == "weekly"))
    assert weekly.remaining_label =~ "42.5"
    assert weekly.source_label == "Elle kayıt"
    assert weekly.reset_label =~ "Europe/Istanbul"
  end

  test "refresh marks Cursor and ChatGPT unsupported and does not invent values" do
    user = user!()
    {:ok, _} = MembershipQuotas.refresh(user.id)
    providers = MembershipQuotas.list_for(user.id)

    cursor = Enum.find(providers, &(&1.id == "cursor"))
    chatgpt = Enum.find(providers, &(&1.id == "chatgpt"))
    antigravity = Enum.find(providers, &(&1.id == "antigravity"))

    assert cursor.auto_status == "unsupported"
    assert chatgpt.auto_status == "unsupported"
    assert antigravity.auto_status == "unavailable"
    assert cursor.auto_detail =~ "üyelik kotası değildir"
    assert chatgpt.auto_detail =~ "ChatGPT üyeliği değildir"

    Enum.each(providers, fn provider ->
      Enum.each(provider.windows, fn window ->
        refute window.remaining_known?
      end)
    end)
  end

  test "Antigravity CLI payload updates remaining fraction and reset" do
    user = user!()

    Application.put_env(:e_any_panel, AntigravityCli,
      runner: fn ->
        AntigravityCli.parse(%{
          "command" => %{
            "data" => %{
              "groups" => [
                %{
                  "buckets" => [
                    %{
                      "id" => "gemini-weekly",
                      "remaining_fraction" => 0.42,
                      "reset_time" => "2026-12-30T05:43:25Z"
                    },
                    %{
                      "id" => "gemini-5h",
                      "remaining_fraction" => 0.9,
                      "reset_time" => "1970-01-01T00:00:00Z"
                    }
                  ]
                }
              ]
            }
          }
        })
      end
    )

    {:ok, _} = MembershipQuotas.refresh(user.id)
    [antigravity] = Enum.filter(MembershipQuotas.list_for(user.id), &(&1.id == "antigravity"))
    weekly = Enum.find(antigravity.windows, &(&1.window_key == "gemini_weekly"))
    five = Enum.find(antigravity.windows, &(&1.window_key == "gemini_5h"))

    assert antigravity.auto_status == "ok"
    assert weekly.remaining_percent == 42.0
    assert weekly.value_source == "agy_cli"
    assert weekly.reset_label =~ "UTC"
    assert five.remaining_percent == 90.0
    assert is_nil(five.resets_at)
  end

  test "failed CLI refresh keeps the previous manual value" do
    user = user!()

    {:ok, _} =
      MembershipQuotas.save_manual(user.id, "antigravity", "gemini_weekly", %{
        "remaining_percent" => "18",
        "timezone" => "Europe/Istanbul"
      })

    Application.put_env(:e_any_panel, AntigravityCli, runner: fn -> {:error, :cli_failed} end)
    {:ok, _} = MembershipQuotas.refresh(user.id)

    [antigravity] = Enum.filter(MembershipQuotas.list_for(user.id), &(&1.id == "antigravity"))
    weekly = Enum.find(antigravity.windows, &(&1.window_key == "gemini_weekly"))

    assert antigravity.auto_status == "error"
    assert weekly.remaining_percent == 18.0
    assert weekly.value_source == "manual"
  end

  test "approaching reset is flagged only when remaining is known" do
    user = user!()
    soon = DateTime.utc_now() |> DateTime.add(2 * 60 * 60, :second) |> DateTime.truncate(:second)

    {:ok, _} =
      MembershipQuotas.save_manual(user.id, "cursor", "included", %{
        "remaining_percent" => "12",
        "resets_at" => EAnyPanel.LocalTime.to_istanbul_input(soon),
        "timezone" => "Europe/Istanbul"
      })

    alerts = MembershipQuotas.approaching(user.id)
    assert Enum.any?(alerts, &(&1.provider == "cursor" and &1.window_key == "included"))
  end

  test "parser ignores payloads without remaining fields" do
    assert {:error, :no_quota_fields} = AntigravityCli.parse(%{"status" => "SUCCESS"})
    assert {:error, :unrecognized_payload} = AntigravityCli.parse("not-json")
  end

  test "owner isolation" do
    owner = user!()
    other = user!()

    {:ok, _} =
      MembershipQuotas.save_manual(owner.id, "cursor", "included", %{
        "remaining_percent" => "55"
      })

    [other_cursor] = Enum.filter(MembershipQuotas.list_for(other.id), &(&1.id == "cursor"))
    included = Enum.find(other_cursor.windows, &(&1.window_key == "included"))
    refute included.remaining_known?
  end
end
