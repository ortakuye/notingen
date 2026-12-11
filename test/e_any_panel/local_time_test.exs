defmodule EAnyPanel.LocalTimeTest do
  use ExUnit.Case, async: true

  alias EAnyPanel.LocalTime

  test "datetime-local input is read as Türkiye time" do
    assert {:ok, utc} = LocalTime.from_istanbul_input("2026-12-11T15:30")
    assert utc == ~U[2026-12-11 12:30:00Z]
  end

  test "display shifts stored UTC into Türkiye time" do
    assert LocalTime.format(~U[2026-12-11 12:30:00Z]) == "11.12.2026 15:30"
    assert LocalTime.to_istanbul_input(~U[2026-12-11 12:30:00Z]) == "2026-12-11T15:30"
  end

  test "invalid input is rejected" do
    assert LocalTime.from_istanbul_input("yarın") == :error
  end
end
