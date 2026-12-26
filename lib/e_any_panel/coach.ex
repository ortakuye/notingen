defmodule EAnyPanel.Coach do
  @moduledoc """
  Activity-agnostic group notebook: members, bulk homework, one-glance progress.

  Default activity is `futbol`. Other slugs such as `fitness`, `yoga` or `satranc`
  reuse the same tables. Roles stay labels plus a light invite join, not RBAC.
  """

  import Ecto.Query
  alias EAnyPanel.{Capabilities, Hub, Repo}
  alias EAnyPanel.Coach.{Assignment, Member, Roster}
  alias EAnyPanel.SkillPath.Packs

  @capability "skill_path"
  @default_activity "futbol"
  @staff_roles ~w(antrenor ogretmen kaptan)
  @roles ~w(antrenor veli ogretmen kaptan arkadas oyuncu)

  def capability_id, do: @capability
  def default_activity, do: @default_activity
  def roles, do: @roles
  def staff_roles, do: @staff_roles

  def enabled?(user_id), do: Capabilities.enabled?(user_id, @capability)
  def require_enabled(user_id), do: Capabilities.require_enabled(user_id, @capability)

  def role_label("antrenor"), do: "Antrenör"
  def role_label("veli"), do: "Veli"
  def role_label("ogretmen"), do: "Öğretmen"
  def role_label("kaptan"), do: "Kaptan"
  def role_label("arkadas"), do: "Arkadaş"
  def role_label("oyuncu"), do: "Oyuncu"
  def role_label(_), do: "Oyuncu"

  def status_label("done"), do: "Tamamladı"
  def status_label("struggled"), do: "Zorlandı"
  def status_label(_), do: "Bekliyor"

  def normalize_activity(nil), do: @default_activity
  def normalize_activity(""), do: @default_activity

  def normalize_activity(slug) do
    slug =
      slug
      |> to_string()
      |> String.downcase()
      |> String.trim()
      |> String.replace("ç", "c")
      |> String.replace("ı", "i")
      |> String.replace(~r/[^a-z0-9-]+/, "")

    case slug do
      "" -> @default_activity
      "football" -> "futbol"
      "futbol" -> "futbol"
      "chess" -> "satranc"
      "satranc" -> "satranc"
      other -> String.slice(other, 0, 40)
    end
  end

  def normalize_track(nil), do: ""
  def normalize_track(track), do: track |> to_string() |> String.trim() |> String.slice(0, 40)

  def normalize_role(nil), do: "oyuncu"
  def normalize_role(""), do: "oyuncu"

  def normalize_role(role) do
    role = role |> to_string() |> String.downcase() |> String.trim()

    cond do
      role in @roles -> role
      role in ["antrenör", "coach", "hoca"] -> "antrenor"
      role in ["öğretmen", "ogretmen", "teacher"] -> "ogretmen"
      role in ["arkadaş", "friend"] -> "arkadas"
      role in ["oyuncu", "player", "uye", "üye"] -> "oyuncu"
      true -> "oyuncu"
    end
  end

  def activity_meta(activity_slug) do
    slug = normalize_activity(activity_slug)

    case slug do
      "futbol" ->
        %{
          slug: slug,
          label: "Futbol",
          note_tag: "Futbol",
          pack_id: "football",
          group_name: "Takımım",
          member_noun: "Oyuncu"
        }

      "fitness" ->
        %{
          slug: slug,
          label: "Fitness",
          note_tag: "Fitness",
          pack_id: "fitness",
          group_name: "Grubum",
          member_noun: "Üye"
        }

      "satranc" ->
        %{
          slug: slug,
          label: "Satranç",
          note_tag: "Satranc",
          pack_id: "chess",
          group_name: "Grubum",
          member_noun: "Öğrenci"
        }

      "yoga" ->
        %{
          slug: slug,
          label: "Yoga",
          note_tag: "Yoga",
          pack_id: nil,
          group_name: "Grubum",
          member_noun: "Üye"
        }

      other ->
        %{
          slug: other,
          label: other,
          note_tag: other,
          pack_id: nil,
          group_name: "Grubum",
          member_noun: "Üye"
        }
    end
  end

  def activity_from_pack("football"), do: "futbol"
  def activity_from_pack("fitness"), do: "fitness"
  def activity_from_pack("chess"), do: "satranc"
  def activity_from_pack(pack_id) when is_binary(pack_id), do: normalize_activity(pack_id)
  def activity_from_pack(_), do: @default_activity

  def moves_for(activity_slug) do
    meta = activity_meta(activity_slug)

    case meta.pack_id && Packs.get(meta.pack_id) do
      %{moves: moves} when is_list(moves) ->
        Enum.map(moves, &%{id: &1.id, title: &1.title})

      _ ->
        []
    end
  end

  def ensure_roster(user_id, activity_slug \\ @default_activity, track_slug \\ "") do
    activity = normalize_activity(activity_slug)
    track = normalize_track(track_slug)
    meta = activity_meta(activity)

    with :ok <- require_enabled(user_id) do
      case Repo.get_by(Roster, user_id: user_id, activity_slug: activity, track_slug: track) do
        %Roster{} = roster ->
          {:ok, roster}

        nil ->
          %Roster{user_id: user_id}
          |> Roster.changeset(%{
            activity_slug: activity,
            track_slug: track,
            name: meta.group_name,
            role: "antrenor",
            invite_code: unique_invite_code()
          })
          |> Repo.insert()
      end
    end
  end

  def get_roster(user_id, activity_slug \\ @default_activity, track_slug \\ "") do
    Repo.get_by(Roster,
      user_id: user_id,
      activity_slug: normalize_activity(activity_slug),
      track_slug: normalize_track(track_slug)
    )
  end

  def update_roster(user_id, attrs, activity_slug \\ @default_activity, track_slug \\ "") do
    attrs = stringify(attrs)

    with :ok <- require_enabled(user_id),
         {:ok, roster} <- ensure_roster(user_id, activity_slug, track_slug) do
      roster
      |> Roster.changeset(%{
        name: present(attrs["name"], roster.name),
        role: normalize_role(attrs["role"] || roster.role)
      })
      |> Repo.update()
    end
  end

  def list_members(user_id, activity_slug \\ @default_activity, track_slug \\ "") do
    with {:ok, roster} <- accessible_roster(user_id, activity_slug, track_slug) do
      members =
        Repo.all(
          from m in Member,
            where: m.roster_id == ^roster.id,
            order_by: [asc: m.name, asc: m.id]
        )

      {:ok, Enum.map(members, &member_card(roster, &1))}
    end
  end

  def add_member(user_id, attrs, activity_slug \\ @default_activity, track_slug \\ "") do
    attrs = stringify(attrs)

    with :ok <- require_enabled(user_id),
         {:ok, roster} <- writable_roster(user_id, activity_slug, track_slug),
         {:ok, member} <- insert_member(roster, attrs) do
      {:ok, member_card(roster, member)}
    end
  end

  def add_members_paste(user_id, text, activity_slug \\ @default_activity, track_slug \\ "") do
    lines = parse_paste(text)

    with :ok <- require_enabled(user_id),
         {:ok, roster} <- writable_roster(user_id, activity_slug, track_slug) do
      members =
        Enum.flat_map(lines, fn attrs ->
          case insert_member(roster, attrs) do
            {:ok, member} -> [member_card(roster, member)]
            _ -> []
          end
        end)

      {:ok, %{added: length(members), members: members}}
    end
  end

  def update_member(user_id, member_id, attrs) do
    attrs = stringify(attrs)

    with :ok <- require_enabled(user_id),
         {:ok, roster, member} <- writable_member(user_id, member_id) do
      case member
           |> Member.changeset(%{
             name: present(attrs["name"], member.name),
             jersey_no: Map.get(attrs, "jersey_no", member.jersey_no),
             group_label: Map.get(attrs, "group_label", member.group_label),
             note: Map.get(attrs, "note", member.note),
             role: normalize_role(attrs["role"] || member.role)
           })
           |> Repo.update() do
        {:ok, updated} -> {:ok, member_card(roster, updated)}
        other -> other
      end
    end
  end

  def give_assignment(user_id, attrs, activity_slug \\ @default_activity, track_slug \\ "") do
    attrs = stringify(attrs)

    with :ok <- require_enabled(user_id),
         {:ok, roster} <- writable_roster(user_id, activity_slug, track_slug),
         {:ok, title} <- assignment_title(roster, attrs),
         members when members != [] <- target_members(roster, attrs) do
      batch_uid = Ecto.UUID.generate()
      due_on = parse_date(attrs["due_on"] || attrs["due"])
      move_ids = normalize_move_ids(attrs["move_ids"] || attrs["moves"])
      coach_note = blank_to_nil(attrs["coach_note"] || attrs["note"])
      save_note? = truthy?(Map.get(attrs, "save_note", true))

      note_id =
        if save_note? do
          save_summary_note(roster, title, members, due_on, coach_note)
        else
          nil
        end

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      assignments =
        Enum.map(members, fn member ->
          {:ok, assignment} =
            %Assignment{
              user_id: roster.user_id,
              roster_id: roster.id,
              member_id: member.id
            }
            |> Assignment.changeset(%{
              activity_slug: roster.activity_slug,
              track_slug: roster.track_slug,
              batch_uid: batch_uid,
              title: title,
              move_ids: move_ids,
              due_on: due_on,
              coach_note: coach_note,
              status: "pending",
              note_id: note_id
            })
            |> Repo.insert()

          touch_member(member, now)
          assignment
        end)

      {:ok, batch_map(roster, batch_uid, assignments)}
    else
      [] -> {:error, :no_members}
      {:error, reason} -> {:error, reason}
    end
  end

  def list_assignments(user_id, activity_slug \\ @default_activity, track_slug \\ "", opts \\ []) do
    filter = opts |> Keyword.get(:filter, "all") |> to_string()

    with {:ok, roster} <- accessible_roster(user_id, activity_slug, track_slug) do
      batches =
        roster.id
        |> load_assignments()
        |> Enum.group_by(& &1.batch_uid)
        |> Enum.map(fn {batch_uid, rows} -> batch_map(roster, batch_uid, rows) end)
        |> Enum.sort_by(& &1.inserted_at, {:desc, DateTime})
        |> filter_batches(filter)

      {:ok, batches}
    end
  end

  def update_assignment_status(user_id, assignment_id, attrs) do
    attrs = stringify(attrs)
    status = normalize_status(attrs["status"])

    with :ok <- require_enabled(user_id),
         {:ok, roster, assignment} <- accessible_assignment(user_id, assignment_id),
         :ok <- allow_status_write(user_id, roster, assignment) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      completed_at =
        if status == "done" do
          now
        else
          nil
        end

      case assignment
           |> Assignment.changeset(%{
             status: status,
             feedback: Map.get(attrs, "feedback", assignment.feedback),
             completed_at: completed_at
           })
           |> Repo.update() do
        {:ok, updated} ->
          if member = Repo.get(Member, updated.member_id), do: touch_member(member, now)
          {:ok, assignment_map(updated)}

        other ->
          other
      end
    end
  end

  def progress(user_id, activity_slug \\ @default_activity, track_slug \\ "") do
    with {:ok, roster} <- accessible_roster(user_id, activity_slug, track_slug),
         {:ok, members} <- list_members_for_roster(user_id, roster),
         {:ok, batches} <- list_assignments_for_roster(roster) do
      pending = Enum.count(Enum.flat_map(batches, & &1.members), &(&1.status != "done"))
      done = Enum.count(Enum.flat_map(batches, & &1.members), &(&1.status == "done"))

      {:ok,
       %{
         roster: roster_map(roster),
         member_count: length(members),
         assignment_count: done + pending,
         done_count: done,
         pending_count: pending,
         members: members,
         batches: batches
       }}
    end
  end

  def invite_preview(code) when is_binary(code) do
    case roster_by_invite(code) do
      %Roster{} = roster ->
        {:ok,
         %{
           invite_code: roster.invite_code,
           name: roster.name,
           activity_slug: roster.activity_slug,
           track_slug: roster.track_slug,
           role: roster.role,
           invite_path: invite_path(roster.invite_code)
         }}

      nil ->
        {:error, :not_found}
    end
  end

  def invite_preview(_), do: {:error, :not_found}

  def join_invite(user_id, code, attrs \\ %{}) do
    attrs = stringify(attrs)

    with %Roster{} = roster <- roster_by_invite(code) || {:error, :not_found},
         :ok <- require_enabled(roster.user_id) do
      cond do
        roster.user_id == user_id ->
          {:ok, %{joined: false, owner: true, roster: roster_map(roster)}}

        member = Repo.get_by(Member, roster_id: roster.id, linked_user_id: user_id) ->
          {:ok,
           %{
             joined: true,
             owner: false,
             member: member_card(roster, member),
             roster: roster_map(roster)
           }}

        true ->
          name =
            present(attrs["name"], nil) ||
              "Katılımcı"

          role = normalize_role(attrs["role"] || "oyuncu")

          case insert_member(roster, %{
                 "name" => name,
                 "role" => role,
                 "linked_user_id" => user_id
               }) do
            {:ok, member} ->
              {:ok,
               %{
                 joined: true,
                 owner: false,
                 member: member_card(roster, member),
                 roster: roster_map(roster)
               }}

            other ->
              other
          end
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def joined_rosters(user_id) do
    Repo.all(
      from m in Member,
        join: r in Roster,
        on: r.id == m.roster_id,
        where: m.linked_user_id == ^user_id,
        order_by: [desc: m.updated_at],
        select: {r, m}
    )
    |> Enum.map(fn {roster, member} ->
      %{roster: roster_map(roster), member: member_card(roster, member)}
    end)
  end

  def my_assignments(user_id) do
    Repo.all(
      from a in Assignment,
        join: m in Member,
        on: m.id == a.member_id,
        where: m.linked_user_id == ^user_id,
        order_by: [desc: a.inserted_at]
    )
    |> Enum.map(&assignment_map/1)
  end

  def invite_path(code), do: "/c/#{code}"

  def mcp(user_id, "coach_roster_get", args, _meta) do
    with {:ok, roster} <-
           ensure_roster(user_id, arg(args, "activity_slug"), arg(args, "track_slug")) do
      {:ok, roster_map(roster)}
    end
  end

  def mcp(user_id, "coach_roster_update", args, _meta) do
    case update_roster(user_id, args, arg(args, "activity_slug"), arg(args, "track_slug")) do
      {:ok, roster} -> {:ok, roster_map(roster)}
      other -> other
    end
  end

  def mcp(user_id, "coach_member_list", args, _meta) do
    case list_members(user_id, arg(args, "activity_slug"), arg(args, "track_slug")) do
      {:ok, members} -> {:ok, %{members: members}}
      other -> other
    end
  end

  def mcp(user_id, "coach_member_add", args, _meta) do
    activity = arg(args, "activity_slug")
    track = arg(args, "track_slug")

    cond do
      is_binary(args["paste"]) and String.trim(args["paste"]) != "" ->
        add_members_paste(user_id, args["paste"], activity, track)

      is_binary(args["text"]) and String.trim(args["text"]) != "" and is_nil(args["name"]) ->
        add_members_paste(user_id, args["text"], activity, track)

      true ->
        add_member(user_id, args, activity, track)
    end
  end

  def mcp(user_id, "coach_assignment_give", args, _meta) do
    give_assignment(user_id, args, arg(args, "activity_slug"), arg(args, "track_slug"))
  end

  def mcp(user_id, "coach_assignment_list", args, _meta) do
    case list_assignments(user_id, arg(args, "activity_slug"), arg(args, "track_slug"),
           filter: arg(args, "filter") || "all"
         ) do
      {:ok, batches} -> {:ok, %{batches: batches}}
      other -> other
    end
  end

  def mcp(user_id, "coach_assignment_status", args, _meta) do
    update_assignment_status(user_id, args["id"] || args["assignment_id"], args)
  end

  def mcp(user_id, "coach_progress", args, _meta) do
    progress(user_id, arg(args, "activity_slug"), arg(args, "track_slug"))
  end

  def mcp(_user_id, "coach_invite_preview", args, _meta) do
    invite_preview(args["code"] || args["invite_code"])
  end

  def mcp(user_id, "coach_invite_join", args, _meta) do
    join_invite(user_id, args["code"] || args["invite_code"], args)
  end

  def mcp(_user_id, _tool, _args, _meta), do: {:error, :not_found}

  def roster_map(%Roster{} = roster) do
    meta = activity_meta(roster.activity_slug)

    %{
      id: roster.id,
      name: roster.name,
      role: roster.role,
      role_label: role_label(roster.role),
      activity_slug: roster.activity_slug,
      track_slug: roster.track_slug,
      activity_label: meta.label,
      invite_code: roster.invite_code,
      invite_path: invite_path(roster.invite_code)
    }
  end

  def parse_paste(text) when is_binary(text) do
    text
    |> String.split(~r/\r?\n/)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&parse_paste_line/1)
    |> Enum.reject(&is_nil/1)
  end

  def parse_paste(_), do: []

  defp parse_paste_line(line) do
    {name, jersey} =
      case Regex.run(~r/^(.*?)(?:\s+#?(\d{1,3}))\s*$/u, line) do
        [_, raw_name, no] -> {String.trim(raw_name), no}
        _ -> {line, nil}
      end

    if name == "" do
      nil
    else
      %{"name" => name, "jersey_no" => jersey, "role" => "oyuncu"}
    end
  end

  defp insert_member(%Roster{} = roster, attrs) do
    attrs = stringify(attrs)

    %Member{user_id: roster.user_id, roster_id: roster.id}
    |> Member.changeset(%{
      name: attrs["name"],
      jersey_no: attrs["jersey_no"] || attrs["number"],
      group_label: attrs["group_label"] || attrs["age_group"] || attrs["idol_path"],
      note: attrs["note"],
      role: normalize_role(attrs["role"] || "oyuncu")
    })
    |> maybe_put_linked(attrs["linked_user_id"])
    |> Repo.insert()
  end

  defp maybe_put_linked(changeset, nil), do: changeset

  defp maybe_put_linked(changeset, linked_user_id) do
    Ecto.Changeset.put_change(changeset, :linked_user_id, parse_id(linked_user_id))
  end

  defp member_card(%Roster{} = roster, %Member{} = member) do
    assignments =
      Repo.all(
        from a in Assignment, where: a.member_id == ^member.id, order_by: [desc: a.updated_at]
      )

    done = Enum.count(assignments, &(&1.status == "done"))
    total = length(assignments)
    last = List.first(assignments)

    %{
      id: member.id,
      roster_id: roster.id,
      name: member.name,
      jersey_no: member.jersey_no,
      group_label: member.group_label,
      note: member.note,
      role: member.role,
      role_label: role_label(member.role),
      linked_user_id: member.linked_user_id,
      done_count: done,
      total_count: total,
      progress_label: "#{done}/#{total} ödev tamam",
      last_activity_at: member.last_activity_at,
      last_title: last && last.title,
      last_status: last && last.status
    }
  end

  defp assignment_map(%Assignment{} = assignment) do
    member = Repo.get(Member, assignment.member_id)

    %{
      id: assignment.id,
      batch_uid: assignment.batch_uid,
      member_id: assignment.member_id,
      member_name: member && member.name,
      member_role: member && member.role,
      title: assignment.title,
      move_ids: assignment.move_ids || [],
      due_on: assignment.due_on,
      coach_note: assignment.coach_note,
      status: assignment.status,
      status_label: status_label(assignment.status),
      feedback: assignment.feedback,
      activity_slug: assignment.activity_slug,
      note_id: assignment.note_id,
      updated_at: assignment.updated_at
    }
  end

  defp batch_map(%Roster{} = roster, batch_uid, assignments) do
    first = List.first(assignments)
    members = Enum.map(assignments, &assignment_map/1)
    done = Enum.count(members, &(&1.status == "done"))

    %{
      batch_uid: batch_uid,
      roster_id: roster.id,
      title: first.title,
      move_ids: first.move_ids || [],
      due_on: first.due_on,
      coach_note: first.coach_note,
      note_id: first.note_id,
      activity_slug: first.activity_slug,
      inserted_at: first.inserted_at,
      done_count: done,
      total_count: length(members),
      members: members
    }
  end

  defp load_assignments(roster_id) do
    Repo.all(
      from a in Assignment,
        where: a.roster_id == ^roster_id,
        order_by: [desc: a.inserted_at, asc: a.id]
    )
  end

  defp filter_batches(batches, "pending") do
    Enum.filter(batches, fn batch -> Enum.any?(batch.members, &(&1.status != "done")) end)
  end

  defp filter_batches(batches, "done") do
    Enum.filter(batches, fn batch ->
      batch.total_count > 0 and Enum.all?(batch.members, &(&1.status == "done"))
    end)
  end

  defp filter_batches(batches, _), do: batches

  defp assignment_title(%Roster{} = roster, attrs) do
    title = attrs["title"] |> to_string() |> String.trim()
    move_ids = normalize_move_ids(attrs["move_ids"] || attrs["moves"])

    cond do
      title != "" ->
        {:ok, title}

      move_ids != [] ->
        titles =
          roster.activity_slug
          |> moves_for()
          |> Enum.filter(&(&1.id in move_ids))
          |> Enum.map(& &1.title)

        {:ok, Enum.join(titles, " · ")}

      true ->
        {:error, :empty}
    end
  end

  defp target_members(%Roster{} = roster, attrs) do
    members =
      Repo.all(from m in Member, where: m.roster_id == ^roster.id, order_by: [asc: m.id])

    ids = parse_id_list(attrs["member_ids"] || attrs["members"])
    all? = truthy?(attrs["all"]) or attrs["scope"] in ["all", "team", "tum", "tüm"] or ids == []

    if all? do
      players = Enum.filter(members, &(&1.role in ["oyuncu", "kaptan", "arkadas"]))
      if players == [], do: members, else: players
    else
      Enum.filter(members, &(&1.id in ids))
    end
  end

  defp save_summary_note(%Roster{} = roster, title, members, due_on, coach_note) do
    meta = activity_meta(roster.activity_slug)
    names = members |> Enum.map(& &1.name) |> Enum.take(8) |> Enum.join(", ")
    extra = if length(members) > 8, do: "…", else: ""
    due = if due_on, do: " · #{Date.to_iso8601(due_on)}", else: ""
    note = if coach_note, do: "\n#{coach_note}", else: ""

    {:ok, entry} =
      Hub.save(roster.user_id, nil, %{
        "kind" => "note",
        "title" => String.slice("#{meta.note_tag} · #{title}", 0, 250),
        "body" => "#{title}#{due}\n#{names}#{extra}#{note}",
        "status" => "open",
        "tags" => "#{meta.note_tag}, Antrenör",
        "category" => String.downcase(meta.note_tag)
      })

    entry.id
  end

  defp accessible_roster(user_id, activity_slug, track_slug) do
    activity = normalize_activity(activity_slug)
    track = normalize_track(track_slug)

    cond do
      roster = get_roster(user_id, activity, track) ->
        {:ok, roster}

      match?(:ok, require_enabled(user_id)) ->
        ensure_roster(user_id, activity, track)

      joined = joined_roster_for(user_id, activity, track) ->
        {:ok, joined}

      true ->
        {:error, :capability_disabled}
    end
  end

  defp writable_roster(user_id, activity_slug, track_slug) do
    with {:ok, roster} <- accessible_roster(user_id, activity_slug, track_slug) do
      if can_manage?(user_id, roster), do: {:ok, roster}, else: {:error, :forbidden}
    end
  end

  defp writable_member(user_id, member_id) do
    with %Member{} = member <- Repo.get(Member, parse_id(member_id)),
         %Roster{} = roster <- Repo.get(Roster, member.roster_id),
         true <- can_manage?(user_id, roster) or member.linked_user_id == user_id do
      {:ok, roster, member}
    else
      _ -> {:error, :not_found}
    end
  end

  defp accessible_assignment(user_id, assignment_id) do
    with %Assignment{} = assignment <- Repo.get(Assignment, parse_id(assignment_id)),
         %Roster{} = roster <- Repo.get(Roster, assignment.roster_id),
         true <- can_view?(user_id, roster) do
      {:ok, roster, assignment}
    else
      _ -> {:error, :not_found}
    end
  end

  defp allow_status_write(user_id, roster, assignment) do
    member = Repo.get(Member, assignment.member_id)

    cond do
      can_manage?(user_id, roster) -> :ok
      member && member.linked_user_id == user_id -> :ok
      true -> {:error, :forbidden}
    end
  end

  defp can_manage?(user_id, %Roster{user_id: user_id}), do: true

  defp can_manage?(user_id, %Roster{} = roster) do
    case Repo.get_by(Member, roster_id: roster.id, linked_user_id: user_id) do
      %Member{role: role} -> role in @staff_roles
      _ -> false
    end
  end

  defp can_view?(user_id, %Roster{} = roster) do
    roster.user_id == user_id or
      not is_nil(Repo.get_by(Member, roster_id: roster.id, linked_user_id: user_id))
  end

  defp joined_roster_for(user_id, activity, track) do
    Repo.one(
      from r in Roster,
        join: m in Member,
        on: m.roster_id == r.id,
        where:
          m.linked_user_id == ^user_id and r.activity_slug == ^activity and r.track_slug == ^track,
        limit: 1
    )
  end

  defp list_members_for_roster(user_id, roster) do
    if can_view?(user_id, roster) do
      members =
        Repo.all(
          from m in Member, where: m.roster_id == ^roster.id, order_by: [asc: m.name, asc: m.id]
        )

      {:ok, Enum.map(members, &member_card(roster, &1))}
    else
      {:error, :forbidden}
    end
  end

  defp list_assignments_for_roster(roster) do
    batches =
      roster.id
      |> load_assignments()
      |> Enum.group_by(& &1.batch_uid)
      |> Enum.map(fn {batch_uid, rows} -> batch_map(roster, batch_uid, rows) end)
      |> Enum.sort_by(& &1.inserted_at, {:desc, DateTime})

    {:ok, batches}
  end

  defp roster_by_invite(code) do
    code = code |> to_string() |> String.trim() |> String.upcase()
    if code == "", do: nil, else: Repo.get_by(Roster, invite_code: code)
  end

  defp unique_invite_code do
    code =
      6
      |> :crypto.strong_rand_bytes()
      |> Base.encode32(padding: false)
      |> String.slice(0, 8)

    if Repo.get_by(Roster, invite_code: code), do: unique_invite_code(), else: code
  end

  defp touch_member(%Member{} = member, now) do
    member
    |> Member.changeset(%{last_activity_at: now})
    |> Repo.update()
  end

  defp normalize_move_ids(nil), do: []

  defp normalize_move_ids(ids) when is_list(ids),
    do: ids |> Enum.map(&to_string/1) |> Enum.reject(&(&1 == ""))

  defp normalize_move_ids(ids) when is_binary(ids) do
    ids
    |> String.split(~r/[, ]+/, trim: true)
  end

  defp normalize_move_ids(_), do: []

  defp normalize_status(status) do
    case status |> to_string() |> String.downcase() do
      s when s in ["done", "tamam", "tamamlandi", "tamamladı"] -> "done"
      s when s in ["struggled", "zorlandi", "zorlandı"] -> "struggled"
      _ -> "pending"
    end
  end

  defp parse_date(nil), do: nil
  defp parse_date(""), do: nil
  defp parse_date(%Date{} = date), do: date

  defp parse_date(value) do
    case Date.from_iso8601(to_string(value)) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_id_list(nil), do: []

  defp parse_id_list(ids) when is_list(ids),
    do: Enum.map(ids, &parse_id/1) |> Enum.reject(&is_nil/1)

  defp parse_id_list(ids) when is_binary(ids) do
    ids |> String.split(~r/[, ]+/, trim: true) |> parse_id_list()
  end

  defp parse_id_list(_), do: []

  defp parse_id(nil), do: nil
  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {n, ""} -> n
      _ -> nil
    end
  end

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp stringify(_), do: %{}

  defp arg(args, key) when is_map(args), do: Map.get(args, key)
  defp arg(_, _), do: nil

  defp present(nil, fallback), do: fallback
  defp present("", fallback), do: fallback

  defp present(value, _fallback) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp present(value, _fallback), do: value

  defp blank_to_nil(nil), do: nil

  defp blank_to_nil(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp blank_to_nil(value), do: value

  defp truthy?(value) when value in [true, "true", "1", 1, "on", "yes"], do: true
  defp truthy?(_), do: false
end
