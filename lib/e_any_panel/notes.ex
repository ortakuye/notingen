defmodule EAnyPanel.Notes do
  @moduledoc """
  Multi-target Markdown notes (MdNotes).

  Server body is stored only when `server` is in `storage_targets`.
  GitHub / desktop / mobile are driven through adapters + sync jobs.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Notes.{Dates, MdNote, MdNoteRevision, MdSyncJob, Storage, StorageSettings}
  alias EAnyPanel.Notes.Storage.GitHub, as: GitHubStorage
  alias EAnyPanel.Documents
  alias EAnyPanel.LocalTime

  def get_settings(user_id) do
    case Repo.get_by(StorageSettings, user_id: user_id) do
      nil ->
        %StorageSettings{user_id: user_id}
        |> StorageSettings.changeset(%{})
        |> Repo.insert!()

      row ->
        row
    end
  end

  def update_settings(user_id, attrs) do
    get_settings(user_id)
    |> StorageSettings.changeset(stringify(attrs))
    |> Repo.update()
  end

  def list_notes(user_id, opts \\ []) do
    q = Keyword.get(opts, :q, "") |> to_string() |> String.trim() |> String.downcase()
    folder = Keyword.get(opts, :folder)
    trash? = Keyword.get(opts, :trash, false)
    favorite? = Keyword.get(opts, :favorite, false)

    base =
      from n in MdNote,
        where: n.user_id == ^user_id,
        order_by: [desc: n.pinned, desc: n.updated_at, desc: n.id]

    base =
      if trash? do
        from n in base, where: not is_nil(n.deleted_at)
      else
        from n in base, where: is_nil(n.deleted_at)
      end

    base =
      if favorite? do
        from n in base, where: n.favorite == true
      else
        base
      end

    base =
      if is_binary(folder) do
        from n in base, where: n.folder_path == ^folder
      else
        base
      end

    rows = Repo.all(base)

    if q == "" do
      rows
    else
      Enum.filter(rows, fn n ->
        hay =
          [n.title, n.folder_path, n.filename, readable_body(n)]
          |> Enum.join("\n")
          |> String.downcase()

        String.contains?(hay, q)
      end)
    end
  end

  def get_note!(user_id, id_or_uid) do
    get_note(user_id, id_or_uid) || raise Ecto.NoResultsError, queryable: MdNote
  end

  def get_note(user_id, id_or_uid) do
    cond do
      match?({_, ""}, Integer.parse(to_string(id_or_uid))) ->
        {int, ""} = Integer.parse(to_string(id_or_uid))
        Repo.get_by(MdNote, id: int, user_id: user_id)

      Ecto.UUID.cast(to_string(id_or_uid)) != :error ->
        {:ok, uid} = Ecto.UUID.cast(to_string(id_or_uid))
        Repo.get_by(MdNote, note_uid: uid, user_id: user_id)

      true ->
        nil
    end
  end

  def create_note(user_id, attrs) do
    settings = get_settings(user_id)
    attrs = stringify(attrs) |> Map.merge(Dates.create_defaults(attrs), fn _k, v1, _v2 -> v1 end)

    targets =
      attrs
      |> Map.get("storage_targets", settings.default_targets)
      |> Storage.normalize_targets()

    body = Map.get(attrs, "body") || ""
    hash = Documents.sha256(body)
    filename = Map.get(attrs, "filename") || filename_from_title(Map.get(attrs, "title") || "Not")

    server_body = if Storage.server_selected?(targets), do: body, else: nil

    sync_status =
      cond do
        targets == ["server"] -> "current"
        "desktop" in targets or "mobile" in targets -> "local_only"
        true -> "pending"
      end

    # One date on create (document_date). Do not invent due_at / completed_at.
    changeset =
      %MdNote{user_id: user_id}
      |> MdNote.changeset(
        Map.merge(attrs, %{
          "filename" => filename,
          "storage_targets" => targets,
          "body" => server_body,
          "content_hash" => hash,
          "sync_status" => sync_status,
          "auto_sync" => Map.get(attrs, "auto_sync", settings.auto_sync),
          "revision" => 1,
          "parent_revision" => nil,
          "due_at" => Map.get(attrs, "due_at"),
          "completed_at" => Map.get(attrs, "completed_at")
        })
      )

    Repo.transaction(fn ->
      note = Repo.insert!(changeset)
      maybe_revision!(note, body, "create")
      note = maybe_push_targets!(note, body, %{"reason" => "create"})
      note
    end)
  end

  def set_dates(user_id, id_or_uid, attrs) do
    note = get_note!(user_id, id_or_uid)
    attrs = stringify(attrs)

    save_note(
      user_id,
      note.id,
      Map.take(attrs, [
        "document_date",
        "due_at",
        "completed_at",
        "reminder_at",
        "all_day",
        "timezone",
        "recurrence",
        "workflow_status",
        "priority",
        "customer",
        "project",
        "sap_module",
        "planned_minutes",
        "actual_minutes"
      ])
    )
  end

  def complete_note(user_id, id_or_uid, opts \\ []) do
    note = get_note!(user_id, id_or_uid)
    at = Keyword.get(opts, :at) || DateTime.utc_now() |> DateTime.truncate(:second)

    save_note(user_id, note.id, %{
      "body" => readable_body(note) || "",
      "completed_at" => at,
      "workflow_status" => "done",
      "actual_minutes" => Keyword.get(opts, :actual_minutes, note.actual_minutes)
    })
  end

  def reopen_note(user_id, id_or_uid) do
    note = get_note!(user_id, id_or_uid)
    # Keep completed_at history in revisions; clear active completion.
    save_note(user_id, note.id, %{
      "body" => readable_body(note) || "",
      "completed_at" => nil,
      "workflow_status" => "open"
    })
  end

  def overdue_list(user_id) do
    list_notes(user_id)
    |> Enum.filter(&Dates.overdue?/1)
  end

  def completed_list(user_id, opts \\ []) do
    from = Keyword.get(opts, :from)
    to = Keyword.get(opts, :to)

    list_notes(user_id)
    |> Enum.filter(fn n ->
      n.completed_at &&
        (is_nil(from) or DateTime.compare(n.completed_at, from) != :lt) &&
        (is_nil(to) or DateTime.compare(n.completed_at, to) != :gt)
    end)
  end

  def calendar_events(user_id, opts \\ []) do
    kinds = Keyword.get(opts, :date_kinds, Dates.date_kinds())
    from = Keyword.get(opts, :from)
    to = Keyword.get(opts, :to)

    list_notes(user_id)
    |> Enum.flat_map(&Dates.calendar_occurrences(&1, kinds))
    |> Enum.filter(fn occ ->
      (is_nil(from) or DateTime.compare(occ.at, from) != :lt) and
        (is_nil(to) or DateTime.compare(occ.at, to) != :gt)
    end)
    |> Enum.sort_by(& &1.at, DateTime)
  end

  def today_summary(user_id) do
    today = LocalTime.today()

    start_utc =
      DateTime.new!(today, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-LocalTime.offset_seconds(), :second)

    stop_utc = DateTime.add(start_utc, 86_400, :second)

    notes = list_notes(user_id)

    %{
      date: today,
      due_today:
        Enum.filter(notes, fn n ->
          n.due_at && DateTime.compare(n.due_at, start_utc) != :lt &&
            DateTime.compare(n.due_at, stop_utc) == :lt
        end)
        |> Enum.map(&public_note/1),
      overdue: overdue_list(user_id) |> Enum.map(&public_note/1),
      completed_today:
        completed_list(user_id, from: start_utc, to: stop_utc) |> Enum.map(&public_note/1),
      created_today:
        Enum.filter(notes, fn n ->
          n.inserted_at && DateTime.compare(n.inserted_at, start_utc) != :lt &&
            DateTime.compare(n.inserted_at, stop_utc) == :lt
        end)
        |> Enum.map(&public_note/1),
      document_today: Enum.filter(notes, &(&1.document_date == today)) |> Enum.map(&public_note/1)
    }
  end

  def save_note(user_id, id_or_uid, attrs) do
    note = get_note!(user_id, id_or_uid)
    attrs = stringify(attrs)

    targets =
      attrs
      |> Map.get("storage_targets", note.storage_targets)
      |> Storage.normalize_targets()

    body =
      case Map.fetch(attrs, "body") do
        {:ok, b} -> b || ""
        :error -> readable_body(note) || ""
      end

    hash = Documents.sha256(body)
    server_body = if Storage.server_selected?(targets), do: body, else: nil

    # Removing server from targets clears body; does not delete other copies.
    next_rev = note.revision + 1

    changeset =
      note
      |> MdNote.changeset(
        Map.merge(attrs, %{
          "storage_targets" => targets,
          "body" => server_body,
          "content_hash" => hash,
          "parent_revision" => note.revision,
          "revision" => next_rev,
          "sync_status" => if(note.auto_sync, do: "pending", else: "local_only")
        })
      )

    Repo.transaction(fn ->
      note = Repo.update!(changeset)
      maybe_revision!(note, body, "save")
      maybe_push_targets!(note, body, %{"reason" => "save"})
    end)
  end

  def soft_delete(user_id, id_or_uid) do
    note = get_note!(user_id, id_or_uid)

    note
    |> MdNote.changeset(%{
      "deleted_at" => DateTime.utc_now() |> DateTime.truncate(:second),
      "sync_status" => "pending"
    })
    |> Repo.update()
  end

  def restore(user_id, id_or_uid) do
    note = get_note!(user_id, id_or_uid)

    note
    |> MdNote.changeset(%{"deleted_at" => nil, "sync_status" => "pending"})
    |> Repo.update()
  end

  def readable_body(%MdNote{body: body}) when is_binary(body), do: body
  def readable_body(_), do: nil

  def open_url(%MdNote{id: id}), do: "/admin/notingen/dosyalar?note=#{id}"

  def public_note(%MdNote{} = n) do
    %{
      id: n.id,
      note_uid: n.note_uid,
      title: n.title,
      folder_path: n.folder_path,
      filename: n.filename,
      revision: n.revision,
      parent_revision: n.parent_revision,
      content_hash: n.content_hash,
      storage_targets: n.storage_targets,
      sync_status: n.sync_status,
      last_synced_at: n.last_synced_at,
      deleted_at: n.deleted_at,
      local_path_hint: n.local_path_hint,
      github_owner: n.github_owner,
      github_repo: n.github_repo,
      github_path: n.github_path,
      has_server_body: not is_nil(n.body),
      open_url: open_url(n),
      updated_at: n.updated_at,
      created_at: n.inserted_at,
      document_date: n.document_date,
      due_at: n.due_at,
      completed_at: n.completed_at,
      reminder_at: n.reminder_at,
      workflow_status: n.workflow_status,
      priority: n.priority,
      customer: n.customer,
      project: n.project,
      overdue?: Dates.overdue?(n),
      completion: Dates.completion_metrics(n)
    }
  end

  def sync_note(user_id, id_or_uid, opts \\ []) do
    note = get_note!(user_id, id_or_uid)
    body = Keyword.get(opts, :body) || readable_body(note) || ""
    meta = %{"reason" => "manual_sync"}

    case maybe_push_targets!(note, body, meta) do
      %MdNote{} = n -> {:ok, n}
      other -> other
    end
  end

  def resolve_conflict(user_id, id_or_uid, choice, opts \\ [])
      when choice in ~w(local remote merge keep_both) do
    note = get_note!(user_id, id_or_uid)
    settings = get_settings(user_id)

    case choice do
      "local" ->
        body = Keyword.get(opts, :body) || readable_body(note) || ""
        save_note(user_id, note.id, %{"body" => body, "sync_status" => "pending"})

      "remote" ->
        with {:ok, remote, sha} <- GitHubStorage.fetch_with_sha(user_id, note, %{}),
             {:ok, n} <-
               save_note(user_id, note.id, %{
                 "body" => remote,
                 "github_sha" => sha,
                 "sync_status" => "current"
               }) do
          {:ok, n}
        end

      "merge" ->
        local = readable_body(note) || ""

        with {:ok, remote, sha} <- GitHubStorage.fetch_with_sha(user_id, note, %{}) do
          merged =
            """
            <!-- NOTINGEN merge #{DateTime.utc_now() |> DateTime.to_iso8601()} -->

            ## Yerel

            #{local}

            ## Uzak (GitHub)

            #{remote}
            """

          save_note(user_id, note.id, %{
            "body" => merged,
            "github_sha" => sha,
            "sync_status" => "pending"
          })
        end

      "keep_both" ->
        with {:ok, remote, _sha} <- GitHubStorage.fetch_with_sha(user_id, note, %{}) do
          create_note(user_id, %{
            "title" => note.title <> " (GitHub kopya)",
            "folder_path" => note.folder_path,
            "body" => remote,
            "storage_targets" => note.storage_targets,
            "github_owner" => note.github_owner || settings.github_default_owner,
            "github_repo" => note.github_repo || settings.github_default_repo
          })
        end
    end
  end

  def enqueue_sync(user_id, note_uid, operation, target, payload \\ %{}) do
    key =
      :crypto.hash(
        :sha256,
        "#{user_id}:#{note_uid}:#{operation}:#{target}:#{payload["revision"]}"
      )
      |> Base.encode16(case: :lower)
      |> String.slice(0, 40)

    %MdSyncJob{}
    |> MdSyncJob.changeset(%{
      user_id: user_id,
      note_uid: note_uid,
      operation: operation,
      target: target,
      payload: payload,
      status: "pending",
      idempotency_key: key,
      next_retry_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.insert(
      on_conflict: :nothing,
      conflict_target: [:user_id, :idempotency_key]
    )
  end

  def process_pending_jobs(user_id, limit \\ 20) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    jobs =
      Repo.all(
        from j in MdSyncJob,
          where:
            j.user_id == ^user_id and j.status == "pending" and
              (is_nil(j.next_retry_at) or j.next_retry_at <= ^now),
          order_by: [asc: j.id],
          limit: ^limit
      )

    Enum.map(jobs, &run_job/1)
  end

  def history(user_id, id_or_uid) do
    note = get_note!(user_id, id_or_uid)

    Repo.all(
      from r in MdNoteRevision,
        where: r.md_note_id == ^note.id and r.user_id == ^user_id,
        order_by: [desc: r.revision],
        limit: 50
    )
  end

  defp run_job(%MdSyncJob{} = job) do
    note = Repo.get_by(MdNote, user_id: job.user_id, note_uid: job.note_uid)

    result =
      case {job.target, job.operation, note} do
        {_, _, nil} ->
          {:error, :note_missing}

        {"github", "write", note} ->
          body = job.payload["body"] || readable_body(note) || ""

          case GitHubStorage.write(job.user_id, Map.from_struct(note), body, job.payload) do
            {:ok, updated} ->
              note
              |> MdNote.changeset(%{
                "github_owner" => updated[:github_owner] || updated["github_owner"],
                "github_repo" => updated[:github_repo] || updated["github_repo"],
                "github_path" => updated[:github_path] || updated["github_path"],
                "github_sha" => updated[:github_sha] || updated["github_sha"],
                "sync_status" => "current",
                "last_synced_at" => DateTime.utc_now() |> DateTime.truncate(:second)
              })
              |> Repo.update()

            error ->
              error
          end

        {"desktop", _, _} ->
          # Client must acknowledge; leave pending until client reports.
          {:ok, :awaiting_client}

        {"mobile", _, _} ->
          {:ok, :awaiting_client}

        {"server", "write", note} ->
          body = job.payload["body"] || ""

          note
          |> MdNote.changeset(%{
            "body" => body,
            "content_hash" => Documents.sha256(body),
            "sync_status" => "current"
          })
          |> Repo.update()

        _ ->
          {:error, :unsupported}
      end

    case result do
      {:ok, :awaiting_client} ->
        job

      {:ok, _} ->
        job |> MdSyncJob.changeset(%{"status" => "done"}) |> Repo.update()

      {:error, reason} ->
        job
        |> MdSyncJob.changeset(%{
          "status" => if(job.attempts >= 4, do: "error", else: "pending"),
          "attempts" => job.attempts + 1,
          "last_error" => truncate_err(reason),
          "next_retry_at" =>
            DateTime.utc_now()
            |> DateTime.add(30 * (job.attempts + 1), :second)
            |> DateTime.truncate(:second)
        })
        |> Repo.update()
    end
  end

  defp maybe_push_targets!(%MdNote{} = note, body, meta) do
    Enum.reduce(note.storage_targets, note, fn target, acc ->
      case target do
        "server" ->
          acc

        "github" ->
          case GitHubStorage.write(note.user_id, Map.from_struct(acc), body, meta) do
            {:ok, updated} ->
              acc
              |> MdNote.changeset(%{
                "github_owner" => updated[:github_owner] || updated["github_owner"],
                "github_repo" => updated[:github_repo] || updated["github_repo"],
                "github_path" => updated[:github_path] || updated["github_path"],
                "github_sha" => updated[:github_sha] || updated["github_sha"],
                "sync_status" => "current",
                "last_synced_at" => DateTime.utc_now() |> DateTime.truncate(:second)
              })
              |> Repo.update!()

            {:error, reason} ->
              _ =
                enqueue_sync(note.user_id, note.note_uid, "write", "github", %{
                  "body" => body,
                  "revision" => note.revision,
                  "error" => truncate_err(reason)
                })

              acc
              |> MdNote.changeset(%{"sync_status" => "error"})
              |> Repo.update!()
          end

        "desktop" ->
          _ =
            enqueue_sync(note.user_id, note.note_uid, "write", "desktop", %{
              "body" => body,
              "revision" => note.revision,
              "path_hint" => acc.local_path_hint
            })

          acc

        "mobile" ->
          _ =
            enqueue_sync(note.user_id, note.note_uid, "write", "mobile", %{
              "body" => body,
              "revision" => note.revision
            })

          acc

        _ ->
          acc
      end
    end)
  end

  defp maybe_revision!(%MdNote{} = note, body, _source) do
    %MdNoteRevision{}
    |> MdNoteRevision.changeset(%{
      md_note_id: note.id,
      user_id: note.user_id,
      revision: note.revision,
      parent_revision: note.parent_revision,
      content_hash: note.content_hash,
      body: if(Storage.server_selected?(note.storage_targets), do: body, else: nil),
      source: "server"
    })
    |> Repo.insert()

    note
  end

  defp filename_from_title(title) do
    Documents.slugify(title) <> ".md"
  end

  defp truncate_err(reason) do
    reason |> inspect() |> String.slice(0, 200)
  end

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      pair -> pair
    end)
  end
end
