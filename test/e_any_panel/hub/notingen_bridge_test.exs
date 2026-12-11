defmodule EAnyPanel.Hub.NotingenBridgeTest do
  use EAnyPanel.DataCase, async: true
  alias EAnyPanel.{Accounts, Hub}
  alias EAnyPanel.Hub.NotingenBridge

  defp admin do
    Accounts.create_user!(%{
      email: "bridge#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "parses DURUM markdown activity rows" do
    md = """
    | Kayıt ID | Tarih | Yapılan iş | Süre (saat) | Sonuç | Sonraki adım |
    | --- | --- | --- | --- | --- | --- |
    | GRA-20261203-001 | 2026-12-03 | KE5Z–DUMMY talebi kaydedildi | Belirtilmedi | Talep kaydı | İncele |
    """

    [row] = NotingenBridge.parse_durum_markdown(md, "Gratis")
    assert row["external_id"] == "GRA-20261203-001"
    assert row["minutes"] == 0
    assert row["work_date"] == "2026-12-03"
    assert row["category"] == "Gratis"
  end

  test "reconcile creates new rows and reports conflicts without overwrite" do
    user = admin()

    rows = [
      %{
        "kind" => "activity",
        "external_id" => "GRA-20261203-001",
        "title" => "GRA-20261203-001 · first",
        "category" => "Gratis",
        "work_date" => "2026-12-03",
        "minutes" => 0,
        "status" => "open",
        "body" => "a"
      }
    ]

    first = NotingenBridge.reconcile(user.id, rows)
    assert length(first.created) == 1

    changed = [
      %{
        hd(rows)
        | "title" => "GRA-20261203-001 · changed",
          "body" => "b"
      }
    ]

    second = NotingenBridge.reconcile(user.id, changed)
    assert second.created == []
    assert length(second.conflicts) == 1
    assert [%{title: "GRA-20261203-001 · first"}] = Hub.list(user.id, "activity", "", "")
  end

  test "customers include OneNote web links for three active projects" do
    names = Enum.map(NotingenBridge.customers(), & &1.name)
    assert names == ["Köksan", "Gratis", "Mata"]

    assert Enum.all?(
             NotingenBridge.customers(),
             &String.starts_with?(&1.onenote_web_url, "https://")
           )
  end
end
