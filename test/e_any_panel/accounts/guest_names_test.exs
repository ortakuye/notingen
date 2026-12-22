defmodule EAnyPanel.Accounts.GuestNamesTest do
  use ExUnit.Case, async: true

  alias EAnyPanel.Accounts.GuestNames

  test "turkish names are warm adjective noun pairs" do
    name = GuestNames.generate("seed-one", "tr")
    assert name =~ ~r/^\S+ \S+/
    refute GuestNames.robotic?(name)
    refute name =~ ~r/guest/i
    refute name =~ ~r/\d/
  end

  test "english names stay deterministic for the same seed" do
    assert GuestNames.generate("same-seed", "en") == GuestNames.generate("same-seed", "en")
    refute GuestNames.generate("same-seed", "en") == GuestNames.generate("other-seed", "en")
  end

  test "token names are stable and locale aware" do
    token = "gst_example_token"
    tr = GuestNames.for_token(token, "tr")
    en = GuestNames.for_token(token, "en")
    assert tr == GuestNames.for_token(token, "tr")
    assert en == GuestNames.for_token(token, "en")
    refute tr == en
  end

  test "robotic labels are detected" do
    assert GuestNames.robotic?("Guest 1234")
    assert GuestNames.robotic?("guest_abcd")
    assert GuestNames.robotic?("guest-xyz")
    refute GuestNames.robotic?("Sakin Bulut")
    refute GuestNames.robotic?("Calm Cloud")
  end

  test "empty signer name falls back to friendly token name" do
    token = "gst_fallback"
    friendly = GuestNames.for_token(token, "tr")
    assert GuestNames.signer_name("", token, "tr") == friendly
    assert GuestNames.signer_name("  ", token, "tr") == friendly
    assert GuestNames.signer_name("Zeynep", token, "tr") == "Zeynep"
  end
end
