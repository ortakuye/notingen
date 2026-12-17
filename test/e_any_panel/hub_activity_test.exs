defmodule EAnyPanel.HubActivityTest do
  use EAnyPanel.DataCase, async: true

  alias EAnyPanel.{Accounts, Hub}

  defp user! do
    Accounts.create_user!(%{
      email: "hubact#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "parse_quick_activity extracts hours ticket module customer" do
    day = ~D[2026-12-15]
    attrs = Hub.parse_quick_activity("2 saat, Köksan, QAS, talep 4512 FI", day)

    assert attrs["minutes"] == 120
    assert attrs["ticket_no"] == "4512"
    assert attrs["category"] == "Köksan"
    assert attrs["sap_module"] == "FI"
    assert attrs["work_date"] == "2026-12-15"
    assert attrs["kind"] == "activity"
  end

  test "parse_quick_activity treats 1 gün as 8 hours" do
    day = ~D[2026-12-15]
    attrs = Hub.parse_quick_activity("1 gün, Gratis, talep 88", day)
    assert attrs["minutes"] == Hub.workday_minutes()
    assert attrs["minutes"] == 480

    half = Hub.parse_quick_activity("0,5 gün, Gratis", day)
    assert half["minutes"] == 240
  end

  test "parse_quick_activity sums hours and minutes and recognizes TRM" do
    day = ~D[2026-12-16]

    attrs =
      Hub.parse_quick_activity(
        "Bugün Köksan'da TRM kavramsalı için 2 saat 30 dakika uzaktan çalıştım",
        day
      )

    assert attrs["minutes"] == 150
    assert attrs["sap_module"] == "TRM"
    assert is_nil(attrs["transport_no"])
    assert attrs["category"] == "Köksan"
  end

  test "parse_quick_activity still reads explicit tr transport codes" do
    day = ~D[2026-12-16]
    attrs = Hub.parse_quick_activity("1 saat, Gratis, tr KOKK900123 MM", day)
    assert attrs["transport_no"] == "KOKK900123"
    assert attrs["sap_module"] == "MM"
  end

  test "activities_on and open_tickets and totals" do
    user = user!()
    today = Date.utc_today()

    {:ok, open} =
      Hub.save(user.id, nil, %{
        "kind" => "activity",
        "title" => "Açık iş",
        "category" => "Gratis",
        "work_date" => Date.to_iso8601(today),
        "minutes" => 30,
        "status" => "open",
        "ticket_no" => "100"
      })

    {:ok, _done} =
      Hub.save(user.id, nil, %{
        "kind" => "activity",
        "title" => "Biten",
        "category" => "Gratis",
        "work_date" => Date.to_iso8601(today),
        "minutes" => 45,
        "status" => "done",
        "ticket_no" => "101"
      })

    rows = Hub.activities_on(user.id, today)
    assert length(rows) == 2

    assert Hub.totals(rows) == [
             %{name: "Gratis", minutes: 75, count: 2, open: 1}
           ]

    assert [%{id: id}] = Hub.open_tickets(user.id)
    assert id == open.id
    assert "Gratis" in Hub.customer_names(user.id)
  end
end
