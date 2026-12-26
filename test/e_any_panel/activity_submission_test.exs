defmodule EAnyPanel.ActivitySubmissionTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Capabilities, Hub, SkillPath}
  alias EAnyPanel.SkillPath.{Media, ReviewerRole, Youtube}

  defp user! do
    Accounts.create_user!(%{
      email: "sub#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  defp enable!(user) do
    {:ok, _} = Capabilities.enable(user.id, "skill_path")
    user
  end

  defp jpeg_bytes do
    <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, "JFIF", 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01,
      0x00, 0x00, 0xFF, 0xD9>>
  end

  defp mp4_bytes do
    <<0, 0, 0, 24, "ftyp", "isom", 0, 0, 0, 0, "isom", "mp41">>
  end

  test "youtube parser accepts watch and shorts, rejects other hosts" do
    assert {:ok, %{id: "0jrcJv1xhvE"}} =
             Youtube.parse("https://www.youtube.com/watch?v=0jrcJv1xhvE")

    assert {:ok, %{id: "0jrcJv1xhvE"}} = Youtube.parse("https://youtu.be/0jrcJv1xhvE")
    assert {:ok, %{id: "0jrcJv1xhvE"}} = Youtube.parse("https://youtube.com/shorts/0jrcJv1xhvE")
    assert {:error, :invalid_url} = Youtube.parse("https://example.test/video.mp4")
    assert {:error, :invalid_url} = Youtube.parse("javascript:alert(1)")
  end

  test "media store rejects traversal, bad types and oversize names" do
    user = user!()
    assert {:ok, meta} = Media.inspect_upload("drill.jpg", jpeg_bytes(), "image/jpeg")
    assert meta.media_kind == "upload_photo"

    assert {:error, :unsupported_type} = Media.inspect_upload("x.exe", "MZ", "application/exe")
    assert {:error, :type_mismatch} = Media.inspect_upload("x.mp4", jpeg_bytes(), "video/mp4")

    assert {:ok, stored} =
             Media.store(user.id, "futbol", 42, "drill.jpg", jpeg_bytes(),
               content_type: "image/jpeg"
             )

    assert stored.relpath == "activity-submissions/futbol/42.jpg"
    assert Media.abs_path(user.id, stored.relpath)
    refute Media.abs_path(user.id, "../etc/passwd")
    refute Media.abs_path(user.id, "activity-submissions/futbol/../../secret")
  end

  test "football photo upload, parent approve, badge and futbol note" do
    athlete = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(athlete.id)

    assert {:ok, attempt} =
             SkillPath.submit_attempt(athlete.id, "trivela", %{
               "bytes" => jpeg_bytes(),
               "filename" => "trivela.jpg",
               "content_type" => "image/jpeg",
               "player_note" => "Topu kestim"
             })

    assert attempt.activity_slug == "futbol"
    assert attempt.media_kind == "upload_photo"
    assert attempt.status == "pending"

    assert {:ok, reviewed} =
             SkillPath.review_attempt(athlete.id, attempt.id, "approved", %{
               "stars" => 2,
               "feedback" => "Güzel deneme",
               "reviewer_role" => "veli"
             })

    assert reviewed.status == "approved"
    assert reviewed.reviewer_role == "veli"
    json = SkillPath.attempt_json(reviewed)
    assert json["approval_badge"] == "Veli Onaylı"
    assert json["activity_slug"] == "futbol"

    notes = Hub.list(athlete.id, "note", "Futbol", "")
    assert Enum.any?(notes, &(&1.body =~ "Veli Onaylı"))
  end

  test "fitness youtube submit and AI review uses activity slug" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.choose_pack(user.id, "fitness")
    {:ok, _} = SkillPath.ensure_profile(user.id, "fitness")

    assert {:ok, attempt} =
             SkillPath.submit_attempt(
               user.id,
               "evde-l1-sinav",
               %{"youtube_url" => "https://youtu.be/0jrcJv1xhvE"},
               "fitness"
             )

    assert attempt.activity_slug == "fitness"
    assert attempt.media_kind == "youtube_url"
    assert {:ok, requested} = SkillPath.request_ai_review(user.id, attempt.id)
    assert requested.status == "ai_requested"

    pending = SkillPath.list_attempts(user.id, status: "ai_requested", activity_slug: "fitness")
    assert Enum.any?(pending, &(&1.id == attempt.id))

    assert {:ok, reviewed} =
             SkillPath.review_attempt(user.id, attempt.id, "approved", %{
               "stars" => 3,
               "feedback" => "Hareket tamam",
               "reviewer_role" => "ai",
               "reviewer_name" => "Cursor"
             })

    assert reviewed.reviewer_role == "ai"
    assert SkillPath.attempt_json(reviewed)["approval_badge"] == "AI Onaylı"
    notes = Hub.list(user.id, "note", "Fitness", "")
    assert Enum.any?(notes, &(&1.body =~ "AI Onaylı"))
  end

  test "reviewer roles stay a simple label set" do
    assert ReviewerRole.normalize("Antrenör") == "antrenor"
    assert ReviewerRole.badge("ogretmen") == "Öğretmen Onaylı"
    assert ReviewerRole.badge("kaptan") == "Kaptan Onaylı"
    assert ReviewerRole.badge("arkadas") == "Arkadaş Onaylı"
    assert "ai" in ReviewerRole.roles()
  end

  test "retry marks practice without mastery badge" do
    user = user!() |> enable!()
    {:ok, _} = SkillPath.ensure_profile(user.id)

    {:ok, attempt} =
      SkillPath.submit_attempt(user.id, "trivela", %{
        "bytes" => mp4_bytes(),
        "filename" => "clip.mp4"
      })

    assert {:ok, reviewed} =
             SkillPath.review_attempt(user.id, attempt.id, "retry_needed", %{
               "reviewer_role" => "ogretmen",
               "feedback" => "Biraz daha yavaş"
             })

    assert reviewed.status == "retry_needed"

    node =
      SkillPath.path(user.id) |> Enum.flat_map(& &1.nodes) |> Enum.find(&(&1.id == "trivela"))

    refute node.badge == "bronze"
  end
end
