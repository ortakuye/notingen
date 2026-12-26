defmodule EAnyPanel.SkillPath.Attempts do
  @moduledoc """
  Move attempts: phone upload or YouTube link, then parent/coach or AI review.
  Approval updates mastery and writes a short #Futbol / #Fitness note.
  """

  import Ecto.Query
  alias EAnyPanel.{Accounts, Hub, Messaging, Repo}
  alias EAnyPanel.SkillPath.{Attempt, Media, NodeProgress, Notes, Packs, ReviewerRole, Youtube}

  def submit(user_id, drill_id, attrs, pack_or_activity) do
    attrs = stringify(attrs)
    pack_id = Packs.pack_id_for(pack_or_activity) || pack_or_activity

    with :ok <- EAnyPanel.SkillPath.require_enabled(user_id),
         %{} = pack <- Packs.get(pack_id) || {:error, :unknown_pack},
         {:ok, profile} <- EAnyPanel.SkillPath.ensure_profile(user_id, pack.id),
         {:ok, media} <- resolve_media(attrs) do
      {node_id, resolved_drill_id, title} = resolve_target(pack, profile, drill_id, attrs)
      move = Packs.move(pack, resolved_drill_id) || %{title: title, id: resolved_drill_id}

      {:ok, note} =
        Notes.upsert(
          user_id,
          nil,
          "Deneme · #{title}",
          "Kısa video / foto denemesi. İnceleme bekliyor.\nHareket: #{title}",
          ["gelisim-deneme"]
        )

      {:ok, attempt} =
        %Attempt{user_id: user_id}
        |> Attempt.changeset(%{
          activity_slug: Packs.activity_slug(pack),
          pack_id: pack.id,
          drill_id: resolved_drill_id,
          node_id: node_id,
          track_slug: profile.active_idol_path || Packs.default_path_id(pack),
          media_url: media[:video_url],
          media_kind: media.media_kind,
          player_note: clip(attrs["player_note"] || attrs["note"] || "", 280),
          status: "pending",
          reviewer_user_id: profile.reviewer_user_id || user_id,
          note_id: note.id
        })
        |> Repo.insert()

      case persist_bytes(user_id, attempt, media) do
        {:ok, attempt} ->
          attempt = notify_reviewer(user_id, attempt, move)
          {:ok, attempt}

        {:error, reason} ->
          Repo.delete(attempt)
          {:error, reason}
      end
    end
  end

  def review(actor_id, attempt_id, decision, attrs \\ %{}) do
    attrs = stringify(attrs)
    decision = normalize_decision(decision || attrs["decision"])
    attempt = Repo.get(Attempt, parse_id(attempt_id))

    cond do
      is_nil(attempt) ->
        {:error, :not_found}

      not can_review?(actor_id, attempt) ->
        {:error, :forbidden}

      attempt.status not in Attempt.open_statuses() ->
        {:error, :already_reviewed}

      decision not in ~w(approved retry_needed) ->
        {:error, :invalid_decision}

      true ->
        apply_review(actor_id, attempt, decision, attrs)
    end
  end

  def request_ai(actor_id, attempt_id) do
    attempt = Repo.get(Attempt, parse_id(attempt_id))

    cond do
      is_nil(attempt) ->
        {:error, :not_found}

      not can_review?(actor_id, attempt) ->
        {:error, :forbidden}

      attempt.status not in Attempt.open_statuses() ->
        {:error, :already_reviewed}

      true ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        attempt
        |> Attempt.changeset(%{status: "ai_requested", ai_requested_at: now})
        |> Repo.update()
    end
  end

  def recent(user_id) do
    Repo.all(
      from a in Attempt,
        where:
          a.status in ["approved", "retry_needed"] and
            (a.reviewer_user_id == ^user_id or a.user_id == ^user_id),
        order_by: [desc: a.id],
        limit: 8
    )
  end

  def pending(user_id) do
    Repo.all(
      from a in Attempt,
        where:
          a.status in ^Attempt.open_statuses() and
            (a.reviewer_user_id == ^user_id or a.user_id == ^user_id),
        order_by: [desc: a.id]
    )
  end

  def list_for_actor(user_id, opts \\ []) do
    statuses = statuses_from_opts(opts)

    pack_id =
      Packs.pack_id_for(
        opt(opts, :pack_id) || opt(opts, :activity_slug) || opt(opts, :activity) || ""
      )

    query =
      from a in Attempt,
        where:
          (a.reviewer_user_id == ^user_id or a.user_id == ^user_id) and a.status in ^statuses,
        order_by: [desc: a.id],
        limit: 50

    query =
      if is_binary(pack_id) and pack_id != "" do
        from a in query, where: a.pack_id == ^pack_id
      else
        query
      end

    Repo.all(query)
  end

  def get(id), do: Repo.get(Attempt, parse_id(id))

  def can_view?(user_id, %Attempt{} = attempt) do
    user_id == attempt.user_id or user_id == attempt.reviewer_user_id
  end

  def can_view?(_, _), do: false

  def public_map(%Attempt{} = attempt) do
    pack = Packs.get(attempt.pack_id)
    move = pack && Packs.move(pack, attempt.drill_id)
    youtube_id = Youtube.id(attempt.media_url)

    %{
      "id" => attempt.id,
      "activity_slug" => attempt.activity_slug,
      "pack_id" => attempt.pack_id,
      "track_slug" => attempt.track_slug,
      "drill_id" => attempt.drill_id,
      "move_id" => attempt.drill_id,
      "node_id" => attempt.node_id || attempt.drill_id,
      "idol_path_id" => attempt.track_slug,
      "title" => (move && move.title) || attempt.drill_id,
      "status" => attempt.status,
      "media_kind" => attempt.media_kind || infer_kind(attempt),
      "media_url" => media_url(attempt),
      "youtube_url" => attempt.media_url,
      "youtube_id" => youtube_id,
      "player_note" => attempt.player_note || "",
      "stars" => attempt.stars,
      "reviewer_kind" => attempt.reviewer_kind,
      "reviewer_role" => attempt.reviewer_role,
      "reviewer_name" => attempt.reviewer_name || "",
      "approval_badge" => approval_badge(attempt),
      "feedback" => attempt.feedback || "",
      "ai_approved" => attempt.status == "approved" and attempt.reviewer_role == "ai",
      "content_type" => attempt.content_type,
      "byte_size" => attempt.byte_size,
      "filename" => attempt.original_filename,
      "inserted_at" => iso(attempt.inserted_at),
      "ai_requested_at" => iso(attempt.ai_requested_at),
      "reviewed_at" => iso(attempt.reviewed_at)
    }
  end

  def public_map(_), do: nil

  def media_file(%Attempt{} = attempt) do
    rel = attempt.media_relpath

    with true <- is_binary(rel) and rel != "",
         path when is_binary(path) <- Media.abs_path(attempt.user_id, rel),
         true <- File.exists?(path) do
      {:ok, path, attempt.content_type || Media.content_type_for(rel)}
    else
      _ -> {:error, :not_found}
    end
  end

  defp apply_review(actor_id, attempt, decision, attrs) do
    stars = parse_stars(attrs["stars"]) || default_stars(decision)
    reviewer_role = resolve_role(attrs)
    reviewer_kind = ReviewerRole.kind(reviewer_role)
    reviewer_name = reviewer_label(actor_id, reviewer_kind, attrs["reviewer_name"])
    feedback = clip(attrs["feedback"] || default_feedback(decision, reviewer_kind), 280)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    {:ok, attempt} =
      attempt
      |> Attempt.changeset(%{
        status: decision,
        stars: stars,
        feedback: feedback,
        reviewer_kind: reviewer_kind,
        reviewer_role: reviewer_role,
        reviewer_name: reviewer_name,
        reviewed_at: now
      })
      |> Repo.update()

    if decision == "approved" do
      award_mastery(attempt, stars)
      write_success_note(attempt)
    else
      mark_retry(attempt)
    end

    {:ok, attempt}
  end

  defp resolve_media(attrs) do
    bytes = attrs["bytes"]
    filename = attrs["filename"] || "attempt.mp4"
    content_type = attrs["content_type"]
    url = blank_to_nil(attrs["youtube_url"] || attrs["video_url"])

    cond do
      is_binary(bytes) and bytes != "" ->
        case Media.inspect_upload(filename, bytes, content_type) do
          {:ok, meta} -> {:ok, Map.merge(meta, %{bytes: bytes, filename: filename})}
          {:error, reason} -> {:error, reason}
        end

      is_binary(url) ->
        case Youtube.parse(url) do
          {:ok, parsed} ->
            {:ok, %{media_kind: "youtube_url", video_url: parsed.url, youtube_id: parsed.id}}

          {:error, reason} ->
            {:error, reason}
        end

      true ->
        {:error, :missing_media}
    end
  end

  defp persist_bytes(_user_id, attempt, %{media_kind: "youtube_url"}), do: {:ok, attempt}

  defp persist_bytes(user_id, attempt, media) do
    case Media.store(
           user_id,
           attempt.activity_slug,
           attempt.id,
           media.filename,
           media.bytes,
           content_type: media.content_type
         ) do
      {:ok, stored} ->
        attempt
        |> Attempt.changeset(%{
          media_relpath: stored.relpath,
          media_kind: stored.media_kind,
          content_type: stored.content_type,
          byte_size: stored.byte_size,
          original_filename: stored.original_filename
        })
        |> Repo.update()

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp resolve_target(pack, profile, submitted_id, attrs) do
    path_id = profile.active_idol_path || Packs.default_path_id(pack)
    node_id = blank_to_nil(attrs["node_id"]) || submitted_id
    step = Packs.path_step(pack, path_id, node_id)
    move = Packs.move(pack, submitted_id)

    cond do
      step ->
        {step.id, step.move_id || submitted_id, step.title}

      move ->
        {submitted_id, submitted_id, move.title}

      true ->
        {submitted_id, submitted_id, submitted_id}
    end
  end

  defp award_mastery(attempt, stars) do
    node_id = attempt.node_id || attempt.drill_id

    row =
      case Repo.get_by(NodeProgress,
             user_id: attempt.user_id,
             pack_id: attempt.pack_id,
             node_id: node_id
           ) do
        nil -> %NodeProgress{user_id: attempt.user_id}
        existing -> existing
      end

    badge = next_badge(row.badge || "none")
    bonus = %{"bronze" => 40, "silver" => 70, "gold" => 100}[badge] || 40
    pack = Packs.get!(attempt.pack_id)
    profile = EAnyPanel.SkillPath.get_profile(attempt.user_id, attempt.pack_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    row
    |> NodeProgress.changeset(%{
      pack_id: attempt.pack_id,
      node_id: node_id,
      status: "done",
      badge: badge,
      mastery_stars: max(row.mastery_stars || 0, stars || 1),
      needs_practice: false,
      practice_count: (row.practice_count || 0) + 1,
      completed_at: row.completed_at || now
    })
    |> Repo.insert_or_update()

    if profile do
      EAnyPanel.SkillPath.apply_mastery_xp(profile.user_id, pack.id, attempt.drill_id, bonus)
    end

    :ok
  end

  defp mark_retry(attempt) do
    node_id = attempt.node_id || attempt.drill_id

    row =
      case Repo.get_by(NodeProgress,
             user_id: attempt.user_id,
             pack_id: attempt.pack_id,
             node_id: node_id
           ) do
        nil -> %NodeProgress{user_id: attempt.user_id}
        existing -> existing
      end

    row
    |> NodeProgress.changeset(%{
      pack_id: attempt.pack_id,
      node_id: node_id,
      status: row.status || "open",
      badge: row.badge || "none",
      needs_practice: true
    })
    |> Repo.insert_or_update()

    :ok
  end

  defp write_success_note(attempt) do
    pack = Packs.get!(attempt.pack_id)
    tag = Packs.note_tag(pack)
    move = Packs.move(pack, attempt.drill_id)
    title = (move && move.title) || attempt.drill_id
    stars = attempt.stars || 1
    who = approval_badge(attempt) || "Onaylandı"
    feedback = attempt.feedback || ""

    body =
      [
        "#{title} hareketi onaylandı.",
        "#{stars} yıldız · #{who}",
        feedback
      ]
      |> Enum.reject(&(&1 in [nil, ""]))
      |> Enum.join("\n")

    Hub.save(attempt.user_id, nil, %{
      "kind" => "note",
      "title" => String.slice("#{tag} · #{title}", 0, 250),
      "body" => body,
      "status" => "open",
      "tags" => tag,
      "category" => Packs.note_category(pack)
    })
  end

  defp notify_reviewer(user_id, attempt, move) do
    reviewer_id = attempt.reviewer_user_id || user_id

    if reviewer_id != user_id do
      case Messaging.ensure_direct(user_id, reviewer_id) do
        {:ok, conv} ->
          case Messaging.send_card_message(user_id, conv.id, %{
                 body: "Hareket denemesi: #{move.title}. İnceleme bekliyor.",
                 attachment_type: "skill_path_attempt",
                 attachment_id: attempt.id
               }) do
            {:ok, msg, _} ->
              save_message(attempt, msg.id, conv.id)

            {:ok, msg} ->
              save_message(attempt, msg.id, conv.id)

            _ ->
              attempt
          end

        _ ->
          attempt
      end
    else
      attempt
    end
  end

  defp save_message(attempt, message_id, conversation_id) do
    {:ok, attempt} =
      attempt
      |> Attempt.changeset(%{message_id: message_id, conversation_id: conversation_id})
      |> Repo.update()

    attempt
  end

  defp can_review?(actor_id, attempt) do
    actor_id == attempt.reviewer_user_id or actor_id == attempt.user_id
  end

  defp normalize_decision(decision) when decision in ~w(approved passed pass), do: "approved"

  defp normalize_decision(decision) when decision in ~w(retry_needed retry fail),
    do: "retry_needed"

  defp normalize_decision(decision) when is_binary(decision), do: decision
  defp normalize_decision(_), do: nil

  defp resolve_role(attrs) do
    raw = attrs["reviewer_role"] || attrs["role"]

    cond do
      ReviewerRole.normalize(raw) ->
        ReviewerRole.normalize(raw)

      attrs["reviewer_kind"] in ~w(ai AI) or attrs["reviewer_type"] in ~w(ai AI) ->
        "ai"

      true ->
        "veli"
    end
  end

  defp approval_badge(%Attempt{status: "approved", reviewer_role: role}) when is_binary(role) do
    ReviewerRole.badge(role)
  end

  defp approval_badge(%Attempt{status: "approved", reviewer_kind: "ai"}),
    do: ReviewerRole.badge("ai")

  defp approval_badge(%Attempt{status: "approved"}), do: ReviewerRole.badge("veli")
  defp approval_badge(_), do: nil

  defp default_stars("approved"), do: 2
  defp default_stars(_), do: 1

  defp default_feedback("approved", "ai"), do: "Hareketi yaptın. Böyle devam."
  defp default_feedback("approved", _), do: "Hareketi yaptın. Aferin."
  defp default_feedback(_, _), do: "Biraz daha pratik. Yavaşça tekrar dene."

  defp reviewer_label(_actor_id, "ai", name) when is_binary(name) and name != "",
    do: clip(name, 80)

  defp reviewer_label(_actor_id, "ai", _), do: "AI"

  defp reviewer_label(_actor_id, _, name) when is_binary(name) and name != "", do: clip(name, 80)

  defp reviewer_label(actor_id, _, _) do
    case Accounts.get_user(actor_id) do
      %{display_name: name} when is_binary(name) and name != "" -> name
      %{email: email} when is_binary(email) -> email
      _ -> "İnceleyici"
    end
  end

  defp statuses_from_opts(opts) do
    raw = opt(opts, :status) || opt(opts, :statuses)

    cond do
      raw in [nil, "", "open", "pending"] ->
        Attempt.open_statuses()

      is_binary(raw) ->
        raw
        |> String.split(",", trim: true)
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(&1 in Attempt.statuses()))
        |> case do
          [] -> Attempt.open_statuses()
          list -> list
        end

      is_list(raw) ->
        Enum.filter(raw, &(&1 in Attempt.statuses()))

      true ->
        Attempt.open_statuses()
    end
  end

  defp media_url(%Attempt{media_kind: "youtube_url", media_url: url}), do: url
  defp media_url(%Attempt{id: id}), do: "/admin/notingen/gelisim/medya/#{id}"

  defp infer_kind(%Attempt{media_relpath: rel}) when is_binary(rel) and rel != "" do
    if Media.photo?(rel), do: "upload_photo", else: "upload_video"
  end

  defp infer_kind(%Attempt{media_url: url}) when is_binary(url) and url != "", do: "youtube_url"
  defp infer_kind(_), do: nil

  defp next_badge("none"), do: "bronze"
  defp next_badge("bronze"), do: "silver"
  defp next_badge("silver"), do: "gold"
  defp next_badge("gold"), do: "gold"
  defp next_badge(_), do: "bronze"

  defp parse_stars(n) when is_integer(n) and n in 1..3, do: n

  defp parse_stars(n) when is_binary(n) do
    case Integer.parse(String.trim(n)) do
      {v, _} when v in 1..3 -> v
      _ -> nil
    end
  end

  defp parse_stars(_), do: nil

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {n, ""} -> n
      _ -> nil
    end
  end

  defp parse_id(_), do: nil

  defp iso(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp iso(%NaiveDateTime{} = dt), do: NaiveDateTime.to_iso8601(dt)
  defp iso(_), do: nil

  defp clip(value, max) do
    value |> to_string() |> String.trim() |> String.slice(0, max)
  end

  defp opt(opts, key) when is_list(opts), do: Keyword.get(opts, key)

  defp opt(opts, key) when is_map(opts),
    do: Map.get(opts, key) || Map.get(opts, Atom.to_string(key))

  defp opt(_, _), do: nil

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp stringify(_), do: %{}

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v), do: v
end
