defmodule EAnyPanel.CoachTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, Coach, Hub}

  defp user! do
    Accounts.create_user!(%{
      email: "coach#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  defp enable!(user) do
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    user
  end

  test "coach stays behind skill_path and defaults to futbol roster" do
    user = user!()
    refute Coach.enabled?(user.id)
    assert {:error, :capability_disabled} = Coach.ensure_roster(user.id)

    enable!(user)
    {:ok, roster} = Coach.ensure_roster(user.id)
    assert roster.activity_slug == "futbol"
    assert roster.name == "Takımım"
    assert roster.role == "antrenor"
    assert is_binary(roster.invite_code)
  end

  test "same tables work for yoga without a new migration" do
    user = user!() |> enable!()
    {:ok, roster} = Coach.ensure_roster(user.id, "yoga")
    assert roster.activity_slug == "yoga"
    assert roster.name == "Grubum"

    {:ok, member} = Coach.add_member(user.id, %{"name" => "Deniz", "role" => "oyuncu"}, "yoga")
    assert member.name == "Deniz"
    assert member.role == "oyuncu"
  end

  test "paste adds members and bulk homework tracks progress" do
    user = user!() |> enable!()
    {:ok, _} = Coach.ensure_roster(user.id)

    {:ok, %{added: 3}} = Coach.add_members_paste(user.id, "Ali #10\nEfe #7\nKerem #4")
    {:ok, members} = Coach.list_members(user.id)
    assert length(members) == 3
    assert Enum.any?(members, &(&1.name == "Ali" and &1.jersey_no == "10"))

    {:ok, batch} =
      Coach.give_assignment(user.id, %{
        "title" => "Günde 5 dk sol ayak duvar pası",
        "all" => true,
        "coach_note" => "Yavaş başla",
        "save_note" => true
      })

    assert batch.total_count == 3
    first = hd(batch.members)
    {:ok, updated} = Coach.update_assignment_status(user.id, first.id, %{"status" => "done"})
    assert updated.status == "done"

    {:ok, progress} = Coach.progress(user.id)
    assert progress.done_count == 1
    assert progress.pending_count == 2

    notes = Hub.list(user.id, "note", "Futbol", "")
    assert Enum.any?(notes, &(&1.tags =~ "Antrenör" and &1.body =~ "duvar pası"))
  end

  test "invite join stores role without changing account admin" do
    owner = user!() |> enable!()
    {:ok, roster} = Coach.ensure_roster(owner.id)
    {:ok, guest} = Accounts.create_guest_user()

    {:ok, preview} = Coach.invite_preview(roster.invite_code)
    assert preview.name == "Takımım"

    {:ok, joined} =
      Coach.join_invite(guest.id, roster.invite_code, %{"name" => "Efe", "role" => "veli"})

    assert joined.joined
    assert joined.member.role == "veli"
    refute Accounts.admin?(guest)
  end

  test "football alias maps to futbol" do
    assert Coach.normalize_activity("football") == "futbol"
    assert Coach.normalize_activity("Satranç") == "satranc"
    assert Coach.normalize_role("antrenör") == "antrenor"
  end
end
