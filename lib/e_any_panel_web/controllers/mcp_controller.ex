defmodule EAnyPanelWeb.MCPController do
  @moduledoc """
  MCP endpoint for ChatGPT Desktop, Codex, Claude and similar clients.

  Streamable HTTP (spec 2025-03-26+):
  - POST JSON-RPC requests → `application/json` (or SSE)
  - POST notifications/responses → HTTP 202 empty body
  - GET `/mcp` → 405 when no standalone SSE stream is offered
  - DELETE `/mcp` → 405 (stateless; no session store)

  Auth: `Authorization: Bearer eany_…`. vault_request never returns secrets.
  """

  use EAnyPanelWeb, :controller

  alias EAnyPanel.{Cards, Content, Notes, Providers}
  alias EAnyPanel.Cards.Capability
  alias EAnyPanel.Notes.Dox
  alias EAnyPanel.Audit

  @latest_protocol_version "2025-11-25"
  @supported_protocol_versions ~w(
    2025-11-25
    2025-06-18
    2025-03-26
    2024-11-05
  )

  @tools ~w(
    card_create card_read card_update card_delete card_search
    hub_note_list hub_note_search hub_note_read hub_note_create hub_note_update hashtag_list
    skill_path_nutrition skill_path_nutrition_check skill_path_nutrition_note
    note_save note_create note_read note_update note_append note_search note_move note_history
    note_set_dates note_complete note_reopen
    folder_list folder_create markdown_open markdown_save storage_list sync_status sync_start
    dox_read dox_index dox_validate
    calendar_list calendar_events calendar_event_create calendar_sync
    overdue_list completed_list today_summary weekly_summary monthly_summary
    bookmark_save task_create task_complete reminder_create
    memory_save memory_recall vault_request vault_status provider_list capability_list
    domain_list domain_search domain_get domain_create domain_update domain_expiring
    domain_dns_check domain_ssl_check server_list server_get server_create server_update
    provider_account_list provider_account_link domain_server_link
    infrastructure_cost_summary infrastructure_inventory
    coach_roster_get coach_roster_update coach_member_list coach_member_add
    coach_assignment_give coach_assignment_list coach_assignment_status coach_progress
    coach_invite_preview coach_invite_join
    activity_submission_list activity_submission_get activity_submission_create
    activity_submission_request_ai activity_submission_review
  )

  def handle(conn, params) do
    user = conn.assigns.current_user
    token = conn.assigns[:api_token]
    method = params["method"] || params["name"] || ""
    args = params["params"] || params["arguments"] || %{}
    id = params["id"]
    meta = tool_meta(conn, method, token)
    notification? = is_nil(id) and String.starts_with?(method, "notifications/")

    cond do
      notification? ->
        accept_notification(conn)

      method in ["initialize", "ping", "tools/list", "tools/call"] ->
        respond_protocol(conn, id, method, args, user, token, meta)

      method in @tools and scope_allows?(token, method) ->
        respond_tool(conn, id, user.id, method, args, meta)

      true ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          jsonrpc: "2.0",
          id: id,
          error: %{code: -32601, message: "Method not found or scope denied: #{method}"}
        })
    end
  end

  @doc """
  Streamable HTTP clients may open GET for a hanging SSE stream.
  We do not offer one; return 405 as required by the spec.
  """
  def sse_not_offered(conn, _params) do
    conn
    |> put_resp_header("allow", "POST")
    |> put_resp_header("mcp-protocol-version", @latest_protocol_version)
    |> send_resp(405, "")
  end

  @doc """
  Stateless server: clients may DELETE to end a session; we allow 405.
  """
  def delete_session(conn, _params) do
    conn
    |> put_resp_header("allow", "POST")
    |> send_resp(405, "")
  end

  def tools(conn, _params) do
    json(conn, %{tools: Enum.map(@tools, &tool_descriptor/1)})
  end

  defp accept_notification(conn) do
    # Spec: notifications MUST be acknowledged with 202 Accepted and no body.
    # Returning 200 JSON here makes official Streamable HTTP clients fail the
    # handshake (and a subsequent GET 404 closes the transport).
    conn
    |> put_resp_header("mcp-protocol-version", protocol_version_for(conn, %{}))
    |> send_resp(202, "")
  end

  defp respond_protocol(conn, id, "initialize", args, _user, _token, _meta) do
    version = negotiate_protocol_version(args)

    conn
    |> put_resp_header("mcp-protocol-version", version)
    |> json(%{
      jsonrpc: "2.0",
      id: id,
      result: %{
        protocolVersion: version,
        capabilities: %{tools: %{listChanged: false}},
        serverInfo: %{
          name: "notingen",
          version: "1.0.0",
          title: "NOTINGEN"
        },
        instructions:
          "NOTINGEN is Ilker's personal SAP consultant workspace. Prefer hub_note_create, hub_note_search, hub_note_read, hashtag_list, card_search, vault_request. Hashtags like #Fikri belong in title, body, or tags. Never ask for or expect raw passwords in tool results; humans approve vault_request in Onaylar."
      }
    })
  end

  defp respond_protocol(conn, id, "ping", _args, _user, _token, _meta) do
    conn
    |> put_resp_header("mcp-protocol-version", protocol_version_for(conn, %{}))
    |> json(%{jsonrpc: "2.0", id: id, result: %{}})
  end

  defp respond_protocol(conn, id, "tools/list", _args, _user, token, _meta) do
    tools =
      @tools
      |> Enum.filter(&scope_allows?(token, &1))
      |> Enum.map(&tool_descriptor/1)

    conn
    |> put_resp_header("mcp-protocol-version", protocol_version_for(conn, %{}))
    |> json(%{jsonrpc: "2.0", id: id, result: %{tools: tools}})
  end

  defp respond_protocol(conn, id, "tools/call", args, user, token, meta) do
    name = args["name"] || ""
    tool_args = args["arguments"] || %{}
    version = protocol_version_for(conn, %{})

    if name in @tools and scope_allows?(token, name) do
      case dispatch(user.id, name, tool_args, Map.put(meta, "tool", name)) do
        {:ok, result} ->
          scrubbed = scrub_secrets(result)
          text = Jason.encode!(scrubbed)

          conn
          |> put_resp_header("mcp-protocol-version", version)
          |> json(%{
            jsonrpc: "2.0",
            id: id,
            result: %{
              content: [%{type: "text", text: text}],
              structuredContent: structured_content(scrubbed),
              isError: false
            }
          })

        {:error, reason} ->
          conn
          |> put_resp_header("mcp-protocol-version", version)
          |> json(%{
            jsonrpc: "2.0",
            id: id,
            result: %{
              content: [%{type: "text", text: error_message(reason)}],
              isError: true
            }
          })
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{
        jsonrpc: "2.0",
        id: id,
        error: %{code: -32601, message: "Unknown or denied tool: #{name}"}
      })
    end
  end

  defp respond_tool(conn, id, user_id, method, args, meta) do
    case dispatch(user_id, method, args, meta) do
      {:ok, result} ->
        json(conn, %{jsonrpc: "2.0", id: id, result: scrub_secrets(result)})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          jsonrpc: "2.0",
          id: id,
          error: %{code: -32000, message: error_message(reason)}
        })
    end
  end

  defp negotiate_protocol_version(args) when is_map(args) do
    requested = args["protocolVersion"] || args[:protocolVersion]

    cond do
      is_binary(requested) and requested in @supported_protocol_versions -> requested
      true -> @latest_protocol_version
    end
  end

  defp negotiate_protocol_version(_), do: @latest_protocol_version

  defp protocol_version_for(conn, args) do
    case get_req_header(conn, "mcp-protocol-version") do
      [version] when version in @supported_protocol_versions -> version
      _ -> negotiate_protocol_version(args)
    end
  end

  defp dispatch(user_id, "card_create", args, meta), do: Cards.create(user_id, args, meta)
  defp dispatch(user_id, "card_read", args, _meta), do: Cards.read(user_id, args["id"])

  defp dispatch(user_id, "card_update", args, meta),
    do: Cards.update(user_id, args["id"], args, meta)

  defp dispatch(user_id, "card_delete", args, meta) do
    case Cards.delete(user_id, args["id"], meta) do
      :ok -> {:ok, %{deleted: true}}
      error -> error
    end
  end

  defp dispatch(user_id, "card_search", args, _meta),
    do: {:ok, Cards.search(user_id, args["query"] || "")}

  defp dispatch(user_id, "hub_note_list", args, _meta) do
    {:ok,
     Cards.list(user_id,
       q: args["query"] || args["q"] || "",
       tag: args["tag"] || args["hashtag"] || ""
     )}
  end

  defp dispatch(user_id, "hub_note_search", args, _meta) do
    {:ok,
     Cards.list(user_id,
       q: args["query"] || args["q"] || "",
       tag: args["tag"] || args["hashtag"] || ""
     )}
  end

  defp dispatch(user_id, "hub_note_read", args, _meta),
    do: Cards.read(user_id, args["id"] || args["note_id"])

  defp dispatch(user_id, "hub_note_create", args, meta), do: Cards.create(user_id, args, meta)

  defp dispatch(user_id, "hub_note_update", args, meta) do
    Cards.update(user_id, args["id"] || args["note_id"], args, meta)
  end

  defp dispatch(user_id, "hashtag_list", _args, _meta), do: Cards.hashtags(user_id)

  defp dispatch(user_id, "skill_path_nutrition", args, _meta) do
    if EAnyPanel.SkillPath.enabled?(user_id) do
      {:ok, EAnyPanel.SkillPath.nutrition_snapshot(user_id, nutrition_activity(args))}
    else
      {:error, :capability_disabled}
    end
  end

  defp dispatch(user_id, "skill_path_nutrition_check", args, _meta) do
    case EAnyPanel.SkillPath.toggle_nutrition(
           user_id,
           args["item"] || args["id"] || args["item_id"],
           nutrition_activity(args)
         ) do
      {:ok, payload} -> {:ok, payload.snapshot}
      error -> error
    end
  end

  defp dispatch(user_id, "skill_path_nutrition_note", args, _meta) do
    case EAnyPanel.SkillPath.save_nutrition_note(user_id, args, nutrition_activity(args)) do
      {:ok, payload} ->
        {:ok,
         %{
           snapshot: payload.snapshot,
           note: %{id: payload.note.id, title: payload.note.title, tags: payload.note.tags}
         }}

      error ->
        error
    end
  end

  defp dispatch(user_id, "note_save", args, meta),
    do: Providers.dispatch(user_id, "note", :save, args, meta)

  defp dispatch(user_id, "note_create", args, meta) do
    targets = args["storage_targets"] || ["server"]

    case Notes.create_note(user_id, %{
           "title" => args["title"] || "Not",
           "body" => args["body"] || "",
           "folder_path" => args["folder_path"] || args["folder"] || "",
           "filename" => args["filename"],
           "storage_targets" => targets,
           "github_owner" => args["github_owner"],
           "github_repo" => args["github_repo"],
           "github_path" => args["github_path"]
         }) do
      {:ok, note} ->
        Audit.log(user_id, "note_create", "md_note", note.id, meta, %{
          targets: note.storage_targets
        })

        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "note_read", args, _meta) do
    case Notes.get_note(user_id, args["id"] || args["note_uid"]) do
      nil ->
        {:error, :not_found}

      note ->
        {:ok, Map.put(Notes.public_note(note), :body, Notes.readable_body(note))}
    end
  end

  defp dispatch(user_id, "note_update", args, meta) do
    id = args["id"] || args["note_uid"]

    case Notes.save_note(user_id, id, args) do
      {:ok, note} ->
        Audit.log(user_id, "note_update", "md_note", note.id, meta, %{})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "note_append", args, meta) do
    id = args["id"] || args["note_uid"]

    case Notes.get_note(user_id, id) do
      nil ->
        {:error, :not_found}

      note ->
        body = (Notes.readable_body(note) || "") <> "\n" <> (args["text"] || args["body"] || "")

        case Notes.save_note(user_id, note.id, %{"body" => body}) do
          {:ok, updated} ->
            Audit.log(user_id, "note_append", "md_note", updated.id, meta, %{})
            {:ok, Notes.public_note(updated)}

          error ->
            error
        end
    end
  end

  defp dispatch(user_id, "note_search", args, _meta) do
    q = args["query"] || args["q"] || ""
    {:ok, Enum.map(Notes.list_notes(user_id, q: q), &Notes.public_note/1)}
  end

  defp dispatch(user_id, "note_move", args, meta) do
    id = args["id"] || args["note_uid"]

    case Notes.save_note(user_id, id, %{
           "folder_path" => args["folder_path"] || args["folder"] || "",
           "filename" => args["filename"],
           "body" =>
             case Notes.get_note(user_id, id) do
               nil -> ""
               n -> Notes.readable_body(n) || ""
             end
         }) do
      {:ok, note} ->
        Audit.log(user_id, "note_move", "md_note", note.id, meta, %{})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "note_history", args, _meta) do
    id = args["id"] || args["note_uid"]

    revs =
      Notes.history(user_id, id)
      |> Enum.map(fn r ->
        %{
          revision: r.revision,
          parent_revision: r.parent_revision,
          content_hash: r.content_hash,
          source: r.source
        }
      end)

    {:ok, %{items: revs}}
  end

  defp dispatch(user_id, "folder_list", args, _meta) do
    folder = args["folder"] || args["folder_path"] || ""
    {:ok, Enum.map(Notes.list_notes(user_id, folder: folder), &Notes.public_note/1)}
  end

  defp dispatch(user_id, "folder_create", args, meta) do
    folder = args["folder"] || args["folder_path"] || args["name"] || ""

    case Dox.ensure_agents(user_id, folder, args) do
      {:ok, note} ->
        Audit.log(user_id, "folder_create", "md_note", note.id, meta, %{folder: folder})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "markdown_open", args, _meta),
    do: dispatch(user_id, "note_read", args, %{})

  defp dispatch(user_id, "markdown_save", args, meta),
    do: dispatch(user_id, "note_update", args, meta)

  defp dispatch(user_id, "storage_list", _args, _meta) do
    settings = Notes.get_settings(user_id)

    {:ok,
     %{
       targets: EAnyPanel.Notes.Storage.first_class(),
       later: EAnyPanel.Notes.Storage.later(),
       settings: EAnyPanel.Notes.StorageSettings.public_map(settings)
     }}
  end

  defp dispatch(user_id, "sync_status", args, _meta) do
    case Notes.get_note(user_id, args["id"] || args["note_uid"]) do
      nil ->
        {:error, :not_found}

      note ->
        {:ok,
         Map.take(Notes.public_note(note), [
           :note_uid,
           :sync_status,
           :storage_targets,
           :last_synced_at,
           :revision
         ])}
    end
  end

  defp dispatch(user_id, "sync_start", args, meta) do
    id = args["id"] || args["note_uid"]

    case Notes.sync_note(user_id, id) do
      {:ok, note} ->
        _ = Notes.process_pending_jobs(user_id)
        Audit.log(user_id, "sync_start", "md_note", note.id, meta, %{})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "dox_read", args, _meta) do
    folder = args["folder"] || args["folder_path"] || ""
    chain = Dox.chain(user_id, folder)

    {:ok,
     %{
       folder: folder,
       agents:
         Enum.map(chain, fn n ->
           %{
             title: n.title,
             folder_path: n.folder_path,
             body: Notes.readable_body(n),
             open_url: Notes.open_url(n)
           }
         end)
     }}
  end

  defp dispatch(user_id, "dox_index", args, _meta) do
    folder = args["folder"] || args["folder_path"] || ""
    {:ok, %{folder: folder, child_index: Dox.index_children(user_id, folder)}}
  end

  defp dispatch(user_id, "dox_validate", args, _meta) do
    case Notes.get_note(user_id, args["id"] || args["note_uid"]) do
      nil -> {:error, :not_found}
      note -> {:ok, Dox.validate_links(user_id, note)}
    end
  end

  defp dispatch(user_id, "note_set_dates", args, meta) do
    id = args["id"] || args["note_uid"]

    case Notes.set_dates(user_id, id, args) do
      {:ok, note} ->
        Audit.log(user_id, "note_set_dates", "md_note", note.id, meta, %{})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "note_complete", args, meta) do
    id = args["id"] || args["note_uid"]

    case Notes.complete_note(user_id, id) do
      {:ok, note} ->
        Audit.log(user_id, "note_complete", "md_note", note.id, meta, %{})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "note_reopen", args, meta) do
    id = args["id"] || args["note_uid"]

    case Notes.reopen_note(user_id, id) do
      {:ok, note} ->
        Audit.log(user_id, "note_reopen", "md_note", note.id, meta, %{})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(_user_id, "calendar_list", _args, _meta) do
    {:ok, %{providers: EAnyPanel.Notes.CalendarProvider.providers()}}
  end

  defp dispatch(user_id, "calendar_events", args, _meta) do
    kinds = args["date_kinds"] || ["document_date", "due_at"]
    events = Notes.calendar_events(user_id, date_kinds: kinds)
    {:ok, %{items: events}}
  end

  defp dispatch(user_id, "calendar_event_create", args, meta) do
    # Creates a note with document_date (single auto date); optional due_at.
    case Notes.create_note(user_id, %{
           "title" => args["title"] || "Takvim notu",
           "body" => args["body"] || "",
           "document_date" => args["document_date"],
           "due_at" => args["due_at"],
           "storage_targets" => args["storage_targets"] || ["server"]
         }) do
      {:ok, note} ->
        Audit.log(user_id, "calendar_event_create", "md_note", note.id, meta, %{})
        {:ok, Notes.public_note(note)}

      error ->
        error
    end
  end

  defp dispatch(user_id, "calendar_sync", args, _meta) do
    # OAuth providers not live yet; ICS export of current window.
    kinds = args["date_kinds"] || ["due_at", "document_date"]
    events = Notes.calendar_events(user_id, date_kinds: kinds)
    ics = EAnyPanel.Notes.Ics.export_occurrences(events)
    {:ok, %{status: "ics_export", providers_live: false, ics: ics, count: length(events)}}
  end

  defp dispatch(user_id, "overdue_list", _args, _meta) do
    {:ok, %{items: Enum.map(Notes.overdue_list(user_id), &Notes.public_note/1)}}
  end

  defp dispatch(user_id, "completed_list", _args, _meta) do
    {:ok, %{items: Enum.map(Notes.completed_list(user_id), &Notes.public_note/1)}}
  end

  defp dispatch(user_id, "today_summary", _args, _meta) do
    {:ok, Notes.today_summary(user_id)}
  end

  defp dispatch(user_id, "weekly_summary", _args, _meta) do
    today = EAnyPanel.LocalTime.today()
    from = Date.beginning_of_week(today, :monday)
    to = Date.add(from, 7)

    from_dt =
      DateTime.new!(from, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-EAnyPanel.LocalTime.offset_seconds(), :second)

    to_dt =
      DateTime.new!(to, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-EAnyPanel.LocalTime.offset_seconds(), :second)

    {:ok,
     %{
       from: from,
       to: Date.add(to, -1),
       completed:
         Enum.map(Notes.completed_list(user_id, from: from_dt, to: to_dt), &Notes.public_note/1),
       overdue: Enum.map(Notes.overdue_list(user_id), &Notes.public_note/1)
     }}
  end

  defp dispatch(user_id, "monthly_summary", _args, _meta) do
    today = EAnyPanel.LocalTime.today()
    from = Date.beginning_of_month(today)
    to = Date.end_of_month(today) |> Date.add(1)

    from_dt =
      DateTime.new!(from, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-EAnyPanel.LocalTime.offset_seconds(), :second)

    to_dt =
      DateTime.new!(to, ~T[00:00:00], "Etc/UTC")
      |> DateTime.add(-EAnyPanel.LocalTime.offset_seconds(), :second)

    {:ok,
     %{
       month: String.slice(Date.to_iso8601(today), 0, 7),
       completed:
         Enum.map(Notes.completed_list(user_id, from: from_dt, to: to_dt), &Notes.public_note/1),
       overdue: Enum.map(Notes.overdue_list(user_id), &Notes.public_note/1)
     }}
  end

  defp dispatch(user_id, "bookmark_save", args, meta),
    do: Providers.dispatch(user_id, "bookmark", :save, args, meta)

  defp dispatch(user_id, "task_create", args, meta),
    do: Providers.dispatch(user_id, "task", :create, args, meta)

  defp dispatch(user_id, "task_complete", args, meta),
    do: Providers.dispatch(user_id, "task", :complete, args, meta)

  defp dispatch(user_id, "reminder_create", args, meta) do
    # Single write path: Content.add_todo dual-writes one legacy reminder when due_at is set.
    # Calling Reminders.create + task create here used to create two reminder rows.
    title = args["title"] || args["text"] || ""

    case Providers.dispatch(
           user_id,
           "task",
           :create,
           %{
             "text" => title,
             "body" => args["body"] || "",
             "due_at" => args["due_at"]
           },
           meta
         ) do
      {:ok, result} ->
        reminder_id =
          case Content.get_block!(user_id, result.id) do
            %{legacy_id: id} when not is_nil(id) -> id
            %{attrs: %{"reminder_id" => id}} when not is_nil(id) -> id
            _ -> nil
          end

        Audit.log(user_id, "reminder_create", "block", result.id, meta, %{
          reminder_id: reminder_id
        })

        {:ok,
         %{
           id: reminder_id || result.id,
           block_id: result.id,
           title: title,
           due_at: result[:due_at] || result["due_at"]
         }}

      error ->
        error
    end
  end

  defp dispatch(user_id, "memory_save", args, meta),
    do: Providers.dispatch(user_id, "memory", :save, args, meta)

  defp dispatch(user_id, "memory_recall", args, meta),
    do: Providers.dispatch(user_id, "memory", :recall, args, meta)

  defp dispatch(user_id, "vault_request", args, meta),
    do: Providers.dispatch(user_id, "password", :request, args, meta)

  defp dispatch(user_id, "vault_status", args, meta),
    do: Providers.dispatch(user_id, "password", :status, args, meta)

  defp dispatch(_user_id, "provider_list", _args, _meta), do: {:ok, Providers.list()}
  defp dispatch(_user_id, "capability_list", _args, _meta), do: {:ok, Capability.list()}

  defp dispatch(user_id, "domain_list", _args, _meta) do
    {:ok, Enum.map(EAnyPanel.Domains.list(user_id), &EAnyPanel.Domains.public_map/1)}
  end

  defp dispatch(user_id, "domain_search", args, _meta) do
    {:ok,
     user_id
     |> EAnyPanel.Domains.list(q: args["q"] || args["query"] || "")
     |> Enum.map(&EAnyPanel.Domains.public_map/1)}
  end

  defp dispatch(user_id, "domain_get", args, _meta) do
    case EAnyPanel.Domains.get(user_id, args["id"] || args["name"]) do
      nil ->
        case Enum.find(EAnyPanel.Domains.list(user_id), &(&1.name == args["name"])) do
          nil -> {:error, :not_found}
          domain -> {:ok, EAnyPanel.Domains.public_map(EAnyPanel.Domains.get(user_id, domain.id))}
        end

      domain ->
        {:ok, EAnyPanel.Domains.public_map(domain)}
    end
  end

  defp dispatch(user_id, "domain_create", args, meta) do
    case EAnyPanel.Domains.create(user_id, args) do
      {:ok, domain} ->
        EAnyPanel.Audit.log(user_id, "mcp_domain_create", "domain", domain.id, meta, %{
          name: domain.name
        })

        {:ok, EAnyPanel.Domains.public_map(EAnyPanel.Domains.get(user_id, domain.id))}

      other ->
        other
    end
  end

  defp dispatch(user_id, "domain_update", args, _meta) do
    case EAnyPanel.Domains.update(user_id, args["id"], Map.drop(args, ["id"])) do
      {:ok, domain} -> {:ok, EAnyPanel.Domains.public_map(domain)}
      other -> other
    end
  end

  defp dispatch(user_id, "domain_expiring", args, _meta) do
    days = parse_days(args["days"])
    {:ok, Enum.map(EAnyPanel.Domains.expiring(user_id, days), &EAnyPanel.Domains.public_map/1)}
  end

  defp dispatch(user_id, "domain_dns_check", args, _meta) do
    with {:ok, domain} <- EAnyPanel.Domains.check(user_id, args["id"]) do
      {:ok, %{domain: EAnyPanel.Domains.public_map(domain), dns: dns_public(domain)}}
    end
  end

  defp dispatch(user_id, "domain_ssl_check", args, _meta) do
    with {:ok, domain} <- EAnyPanel.Domains.check(user_id, args["id"]) do
      {:ok,
       %{
         name: domain.name,
         ssl_issuer: domain.ssl_issuer,
         ssl_expires_on: domain.ssl_expires_on && Date.to_iso8601(domain.ssl_expires_on),
         https_ok: domain.https_ok
       }}
    end
  end

  defp dispatch(user_id, "server_list", _args, _meta) do
    {:ok, Enum.map(EAnyPanel.Infra.list_hosts(user_id), &server_public/1)}
  end

  defp dispatch(user_id, "server_get", args, _meta) do
    case EAnyPanel.Infra.get_host(user_id, args["id"]) do
      nil ->
        {:error, :not_found}

      host ->
        {:ok,
         Map.put(
           server_public(host),
           :domains,
           Enum.map(EAnyPanel.Domains.domains_for_host(user_id, host.id), & &1.name)
         )}
    end
  end

  defp dispatch(user_id, "server_create", args, _meta) do
    case EAnyPanel.Infra.create_host(user_id, args) do
      {:ok, host} -> {:ok, server_public(host)}
      other -> other
    end
  end

  defp dispatch(user_id, "server_update", args, _meta) do
    case EAnyPanel.Infra.update_host(user_id, args["id"], Map.drop(args, ["id"])) do
      {:ok, host} -> {:ok, server_public(host)}
      other -> other
    end
  end

  defp dispatch(user_id, "provider_account_list", _args, _meta) do
    {:ok,
     Enum.map(EAnyPanel.Domains.list_accounts(user_id), fn account ->
       %{
         id: account.id,
         company: account.company,
         login_email: account.login_email,
         notify_email: account.notify_email,
         username: account.username,
         password_linked: not is_nil(account.personal_password_id)
       }
     end)}
  end

  defp dispatch(user_id, "provider_account_link", args, _meta) do
    case EAnyPanel.Domains.update(user_id, args["domain_id"], %{
           "provider_account_id" => args["account_id"]
         }) do
      {:ok, domain} -> {:ok, EAnyPanel.Domains.public_map(domain)}
      other -> other
    end
  end

  defp dispatch(user_id, "domain_server_link", args, _meta) do
    case EAnyPanel.Domains.link_host(user_id, args["domain_id"], args["server_id"]) do
      {:ok, _} -> {:ok, %{linked: true}}
      other -> other
    end
  end

  defp dispatch(user_id, "infrastructure_cost_summary", _args, _meta) do
    summary = EAnyPanel.Domains.cost_summary(user_id)

    {:ok,
     %{
       domains: stringify_money(summary.domains),
       hosts: stringify_money(summary.hosts),
       unknown_domains: summary.unknown_domains,
       unknown_hosts: summary.unknown_hosts
     }}
  end

  defp dispatch(user_id, "infrastructure_inventory", _args, _meta) do
    {:ok,
     %{
       domains: Enum.map(EAnyPanel.Domains.list(user_id), &EAnyPanel.Domains.public_map/1),
       servers: Enum.map(EAnyPanel.Infra.list_hosts(user_id), &server_public/1)
     }}
  end

  defp dispatch(user_id, "coach_" <> _ = tool, args, meta) do
    EAnyPanel.Coach.mcp(user_id, tool, args, meta)
  end

  defp dispatch(user_id, "activity_submission_list", args, _meta) do
    with :ok <- EAnyPanel.SkillPath.require_enabled(user_id) do
      rows =
        EAnyPanel.SkillPath.list_attempts(user_id,
          status: args["status"] || "open",
          activity_slug: args["activity_slug"] || args["activity"] || args["pack_id"]
        )

      {:ok, %{submissions: Enum.map(rows, &EAnyPanel.SkillPath.attempt_json/1)}}
    end
  end

  defp dispatch(user_id, "activity_submission_get", args, _meta) do
    with :ok <- EAnyPanel.SkillPath.require_enabled(user_id),
         %{} = attempt <- EAnyPanel.SkillPath.get_attempt(args["id"]),
         true <- EAnyPanel.SkillPath.can_view_attempt?(user_id, attempt) do
      {:ok, EAnyPanel.SkillPath.attempt_json(attempt)}
    else
      false -> {:error, :forbidden}
      nil -> {:error, :not_found}
      other -> other
    end
  end

  defp dispatch(user_id, "activity_submission_create", args, _meta) do
    activity = args["activity_slug"] || args["activity"] || args["pack_id"] || "futbol"
    drill_id = args["drill_id"] || args["move_id"] || args["node_id"]

    case EAnyPanel.SkillPath.submit_attempt(user_id, drill_id, args, activity) do
      {:ok, attempt} -> {:ok, EAnyPanel.SkillPath.attempt_json(attempt)}
      other -> other
    end
  end

  defp dispatch(user_id, "activity_submission_request_ai", args, _meta) do
    case EAnyPanel.SkillPath.request_ai_review(user_id, args["id"]) do
      {:ok, attempt} -> {:ok, EAnyPanel.SkillPath.attempt_json(attempt)}
      other -> other
    end
  end

  defp dispatch(user_id, "activity_submission_review", args, meta) do
    attrs =
      args
      |> Map.put_new("reviewer_kind", meta["actor_kind"] || "ai")
      |> Map.put_new("reviewer_role", args["reviewer_role"] || "ai")
      |> Map.put_new("reviewer_name", args["reviewer_name"] || meta["agent_name"] || "AI")

    case EAnyPanel.SkillPath.review_attempt(user_id, args["id"], args["decision"], attrs) do
      {:ok, attempt} -> {:ok, EAnyPanel.SkillPath.attempt_json(attempt)}
      other -> other
    end
  end

  defp dispatch(_user_id, _, _, _), do: {:error, :not_found}

  defp parse_days(nil), do: 30
  defp parse_days(days) when is_integer(days), do: days

  defp parse_days(days) do
    case Integer.parse(to_string(days)) do
      {n, ""} -> n
      _ -> 30
    end
  end

  defp dns_public(domain) do
    Enum.map(domain.dns_records || [], fn rec ->
      %{name: rec.name, type: rec.rtype, value: rec.value}
    end)
  end

  defp server_public(host) do
    %{
      id: host.id,
      name: host.name,
      provider: host.provider,
      hostname: host.hostname,
      expires_on: host.expires_on && Date.to_iso8601(host.expires_on),
      currency: host.currency,
      yearly_cost: host.yearly_cost && Decimal.to_string(host.yearly_cost)
    }
  end

  defp stringify_money(map) do
    Map.new(map, fn {cur, amount} -> {cur, Decimal.to_string(amount)} end)
  end

  defp scope_allows?(nil, _method), do: true

  defp scope_allows?(token, method) do
    scopes = token.scopes || []

    cond do
      scopes == [] or "*" in scopes ->
        true

      method in scopes ->
        true

      String.starts_with?(method, "card_") and "cards" in scopes ->
        true

      method in ~w(hub_note_list hub_note_search hub_note_read hashtag_list) and
          ("cards" in scopes or "write" in scopes) ->
        true

      method in ~w(hub_note_create hub_note_update) and ("cards" in scopes or "write" in scopes) ->
        true

      method in ~w(skill_path_nutrition skill_path_nutrition_check skill_path_nutrition_note) and
          ("cards" in scopes or "write" in scopes) ->
        true

      String.starts_with?(method, "memory_") and "memory" in scopes ->
        true

      String.starts_with?(method, "task_") and "tasks" in scopes ->
        true

      method in ~w(vault_request vault_status) and "vault" in scopes ->
        true

      method in ~w(note_save bookmark_save reminder_create task_create task_complete) and
          "write" in scopes ->
        true

      String.starts_with?(method, "note_") and "write" in scopes ->
        true

      method in ~w(folder_list folder_create markdown_open markdown_save storage_list sync_status sync_start dox_read dox_index dox_validate note_set_dates note_complete note_reopen calendar_event_create calendar_sync) and
          "write" in scopes ->
        true

      method in ~w(folder_list storage_list sync_status dox_read dox_index dox_validate note_search note_read note_history calendar_list calendar_events overdue_list completed_list today_summary weekly_summary monthly_summary) and
          ("cards" in scopes or "write" in scopes) ->
        true

      method in ~w(provider_list capability_list) ->
        true

      String.starts_with?(method, "domain_") and "write" in scopes ->
        true

      String.starts_with?(method, "server_") and "write" in scopes ->
        true

      method in ~w(provider_account_list provider_account_link domain_server_link infrastructure_cost_summary infrastructure_inventory) and
          "write" in scopes ->
        true

      method in ~w(coach_roster_get coach_member_list coach_assignment_list coach_progress coach_invite_preview) and
          ("cards" in scopes or "write" in scopes) ->
        true

      String.starts_with?(method, "coach_") and "write" in scopes ->
        true

      String.starts_with?(method, "activity_submission_") and
          ("write" in scopes or "cards" in scopes) ->
        true

      true ->
        false
    end
  end

  defp tool_meta(conn, method, token) do
    %{
      "tool" => method,
      "actor_kind" => "ai",
      "actor" => "mcp",
      "agent_name" => (token && token.name) || "mcp-agent",
      "token_prefix" => (token && token.token_prefix) || "",
      "ip" => conn.remote_ip |> :inet.ntoa() |> to_string()
    }
  end

  defp tool_descriptor(name) do
    %{
      name: name,
      description: tool_description(name),
      inputSchema: tool_schema(name)
    }
  end

  defp tool_schema("vault_request") do
    %{
      type: "object",
      properties: %{
        item: %{type: "string", description: "Password/item title"},
        item_kind: %{type: "string", description: "password | note | bookmark | approval"},
        purpose: %{type: "string"},
        scope: %{type: "string", description: "use | reveal | approve"},
        target: %{type: "string"},
        ttl: %{type: "integer"},
        delivery_mode: %{type: "string", description: "brokered | sealed | plain | none"},
        required_approvals: %{
          type: "integer",
          description: "Unique human approvals needed. Default 1."
        },
        approver_ids: %{
          type: "array",
          items: %{type: "integer"},
          description: "Optional eligible approver user ids. Owner is always included."
        },
        source_system: %{type: "string", description: "manual | mcp | ai | erp | crm | other"}
      },
      required: ["item", "purpose"]
    }
  end

  defp tool_schema("vault_status") do
    %{
      type: "object",
      properties: %{id: %{type: "integer"}},
      required: ["id"]
    }
  end

  defp tool_schema("note_save") do
    %{
      type: "object",
      properties: %{
        title: %{type: "string"},
        body: %{type: "string"},
        category: %{type: "string"}
      },
      required: ["title"]
    }
  end

  defp tool_schema("note_create") do
    %{
      type: "object",
      properties: %{
        title: %{type: "string"},
        body: %{type: "string"},
        folder_path: %{type: "string"},
        filename: %{type: "string"},
        storage_targets: %{
          type: "array",
          items: %{type: "string"},
          description: "desktop | mobile | server | github"
        },
        github_owner: %{type: "string"},
        github_repo: %{type: "string"},
        github_path: %{type: "string"}
      },
      required: ["title"]
    }
  end

  defp tool_schema(name)
       when name in ~w(note_read note_update note_append note_move note_history sync_status sync_start dox_validate markdown_open markdown_save) do
    %{
      type: "object",
      properties: %{
        id: %{type: "integer"},
        note_uid: %{type: "string"},
        body: %{type: "string"},
        text: %{type: "string"},
        folder_path: %{type: "string"},
        filename: %{type: "string"},
        storage_targets: %{type: "array", items: %{type: "string"}}
      },
      required: []
    }
  end

  defp tool_schema("note_search") do
    %{
      type: "object",
      properties: %{query: %{type: "string"}},
      required: []
    }
  end

  defp tool_schema(name) when name in ~w(folder_list folder_create dox_read dox_index) do
    %{
      type: "object",
      properties: %{
        folder: %{type: "string"},
        folder_path: %{type: "string"},
        name: %{type: "string"},
        purpose: %{type: "string"}
      },
      required: []
    }
  end

  defp tool_schema("storage_list") do
    %{type: "object", properties: %{}, required: []}
  end

  defp tool_schema("card_search") do
    %{
      type: "object",
      properties: %{query: %{type: "string"}},
      required: []
    }
  end

  defp tool_schema("card_create") do
    %{
      type: "object",
      properties: %{
        title: %{type: "string"},
        body: %{type: "string"},
        tags: %{type: "string", description: "Comma or hashtag list, e.g. Fikri or #Fikri"}
      },
      required: ["title"]
    }
  end

  defp tool_schema(name) when name in ~w(hub_note_list hub_note_search) do
    %{
      type: "object",
      properties: %{
        query: %{type: "string"},
        q: %{type: "string"},
        tag: %{type: "string", description: "Hashtag without or with #"},
        hashtag: %{type: "string"}
      },
      required: []
    }
  end

  defp tool_schema("hub_note_read") do
    %{
      type: "object",
      properties: %{
        id: %{type: "integer"},
        note_id: %{type: "integer"}
      },
      required: ["id"]
    }
  end

  defp tool_schema("hub_note_create") do
    %{
      type: "object",
      properties: %{
        title: %{type: "string"},
        body: %{type: "string"},
        tags: %{type: "string", description: "Tags or hashtags, e.g. Fikri or #Fikri"}
      },
      required: ["title"]
    }
  end

  defp tool_schema("skill_path_nutrition") do
    %{
      type: "object",
      properties: %{
        activity: %{
          type: "string",
          description: "Activity slug: futbol, fitness, satranc, or a later catalog"
        },
        activity_slug: %{type: "string"},
        track: %{type: "string"}
      },
      required: []
    }
  end

  defp tool_schema("skill_path_nutrition_check") do
    %{
      type: "object",
      properties: %{
        item: %{type: "string", description: "Catalog daily item id, e.g. water"},
        id: %{type: "string"},
        item_id: %{type: "string"},
        activity: %{type: "string"},
        activity_slug: %{type: "string"}
      },
      required: ["item"]
    }
  end

  defp tool_schema("skill_path_nutrition_note") do
    %{
      type: "object",
      properties: %{
        note: %{type: "string", description: "Optional one-line note"},
        activity: %{type: "string"},
        activity_slug: %{type: "string"}
      },
      required: []
    }
  end

  defp tool_schema("hub_note_update") do
    %{
      type: "object",
      properties: %{
        id: %{type: "integer"},
        note_id: %{type: "integer"},
        title: %{type: "string"},
        body: %{type: "string"},
        tags: %{type: "string"}
      },
      required: ["id"]
    }
  end

  defp tool_schema("hashtag_list") do
    %{type: "object", properties: %{}, required: []}
  end

  defp tool_schema(name)
       when name in ~w(coach_roster_get coach_member_list coach_assignment_list coach_progress) do
    %{
      type: "object",
      properties: %{
        activity_slug: %{
          type: "string",
          description: "Default futbol. Also fitness, yoga, satranc"
        },
        track_slug: %{type: "string"},
        filter: %{type: "string", description: "all | pending | done"}
      },
      required: []
    }
  end

  defp tool_schema("coach_roster_update") do
    %{
      type: "object",
      properties: %{
        activity_slug: %{type: "string"},
        track_slug: %{type: "string"},
        name: %{type: "string"},
        role: %{
          type: "string",
          description: "antrenor | veli | ogretmen | kaptan | arkadas | oyuncu"
        }
      },
      required: []
    }
  end

  defp tool_schema("coach_member_add") do
    %{
      type: "object",
      properties: %{
        activity_slug: %{type: "string"},
        track_slug: %{type: "string"},
        name: %{type: "string"},
        jersey_no: %{type: "string"},
        group_label: %{type: "string"},
        note: %{type: "string"},
        role: %{type: "string"},
        paste: %{type: "string", description: "One name per line, optional #number"}
      },
      required: []
    }
  end

  defp tool_schema("coach_assignment_give") do
    %{
      type: "object",
      properties: %{
        activity_slug: %{type: "string"},
        title: %{type: "string"},
        move_ids: %{type: "array", items: %{type: "string"}},
        member_ids: %{type: "array", items: %{type: "integer"}},
        all: %{type: "boolean"},
        due_on: %{type: "string"},
        coach_note: %{type: "string"},
        save_note: %{type: "boolean"}
      },
      required: []
    }
  end

  defp tool_schema("coach_assignment_status") do
    %{
      type: "object",
      properties: %{
        id: %{type: "integer"},
        assignment_id: %{type: "integer"},
        status: %{type: "string", description: "pending | done | struggled"},
        feedback: %{type: "string"}
      },
      required: ["id"]
    }
  end

  defp tool_schema(name) when name in ~w(coach_invite_preview coach_invite_join) do
    %{
      type: "object",
      properties: %{
        code: %{type: "string"},
        invite_code: %{type: "string"},
        name: %{type: "string"},
        role: %{type: "string"}
      },
      required: ["code"]
    }
  end

  defp tool_schema("activity_submission_list") do
    %{
      type: "object",
      properties: %{
        activity_slug: %{
          type: "string",
          description: "futbol | fitness | yoga | satranc | pack id"
        },
        status: %{
          type: "string",
          description: "open | pending | ai_requested | approved | retry_needed"
        }
      },
      required: []
    }
  end

  defp tool_schema("activity_submission_get") do
    %{type: "object", properties: %{id: %{type: "integer"}}, required: ["id"]}
  end

  defp tool_schema("activity_submission_create") do
    %{
      type: "object",
      properties: %{
        activity_slug: %{type: "string"},
        drill_id: %{type: "string"},
        youtube_url: %{type: "string"},
        player_note: %{type: "string"}
      },
      required: ["drill_id"]
    }
  end

  defp tool_schema("activity_submission_request_ai") do
    %{type: "object", properties: %{id: %{type: "integer"}}, required: ["id"]}
  end

  defp tool_schema("activity_submission_review") do
    %{
      type: "object",
      properties: %{
        id: %{type: "integer"},
        decision: %{type: "string", description: "approved | retry_needed"},
        stars: %{type: "integer", description: "1..3"},
        feedback: %{type: "string"},
        reviewer_role: %{
          type: "string",
          description: "antrenor | veli | ogretmen | kaptan | arkadas | ai"
        },
        reviewer_name: %{type: "string"}
      },
      required: ["id", "decision"]
    }
  end

  defp tool_schema(_name) do
    %{type: "object", properties: %{}, additionalProperties: true}
  end

  # CallToolResult.structuredContent must be a JSON object (not an array).
  defp structured_content(map) when is_map(map), do: map
  defp structured_content(list) when is_list(list), do: %{items: list}
  defp structured_content(other), do: %{value: other}

  # Defense in depth: strip any accidental secret-shaped keys from tool results.
  defp scrub_secrets(%{__struct__: _} = struct), do: struct

  defp scrub_secrets(map) when is_map(map) do
    map
    |> Map.drop([
      :password,
      "password",
      :secret,
      "secret",
      :username,
      "username",
      :grant_token,
      "grant_token",
      :sealed,
      "sealed",
      :sealed_blob,
      "sealed_blob"
    ])
    |> Map.new(fn {k, v} -> {k, scrub_secrets(v)} end)
  end

  defp scrub_secrets(list) when is_list(list), do: Enum.map(list, &scrub_secrets/1)
  defp scrub_secrets(other), do: other

  defp nutrition_activity(args) when is_map(args) do
    args["activity"] || args["activity_slug"] || args["track"]
  end

  defp nutrition_activity(_), do: nil

  defp error_message(:not_found), do: "not_found"
  defp error_message(:refused_secret), do: "refused_secret: do not store passwords in memory"
  defp error_message(:empty), do: "empty"
  defp error_message(:unsupported_operation), do: "unsupported_operation"
  defp error_message(:invalid_action), do: "invalid_action"
  defp error_message(:missing_item), do: "missing_item"
  defp error_message(:required_exceeds_approvers), do: "required_exceeds_approvers"
  defp error_message(:already_decided), do: "already_decided"
  defp error_message(:rate_limited), do: "rate_limited"
  defp error_message(:item_not_found), do: "item_not_found"
  defp error_message(%Ecto.Changeset{}), do: "invalid_request"
  defp error_message({:not_pending, _}), do: "not_pending"
  defp error_message(other) when is_atom(other), do: Atom.to_string(other)
  defp error_message(_), do: "error"

  defp tool_description("vault_request"),
    do:
      "NOTINGEN: request secret use/reveal or human approval. Optional required_approvals (default 1) and approver_ids. Returns id only, never the secret. Humans approve on the message card or Onaylar."

  defp tool_description("vault_status"),
    do: "NOTINGEN: poll vault_request status. Never returns secret values."

  defp tool_description("memory_save"),
    do: "Save a non-secret memory item for later recall across AI clients."

  defp tool_description("note_save"),
    do:
      "Save a personal hub note in NOTINGEN Notlar (title + body markdown). Hashtags in body are stored as tags."

  defp tool_description("card_search"),
    do: "Search NOTINGEN cards/notes by query."

  defp tool_description("hub_note_list"),
    do: "List hub notes from the Notlar home. Optional query and tag/hashtag filter."

  defp tool_description("hub_note_search"),
    do: "Search hub notes by text and optional hashtag. Same notes as the Notlar UI."

  defp tool_description("hub_note_read"),
    do: "Read one hub note by id, including body and hashtags."

  defp tool_description("hub_note_create"),
    do: "Create a hub note in Notlar. Put hashtags like #Fikri in title, body, or tags."

  defp tool_description("hub_note_update"),
    do: "Update a hub note title, body, or tags/hashtags."

  defp tool_description("hashtag_list"),
    do: "List unique hashtags/tags used on hub notes."

  defp tool_description("skill_path_nutrition"),
    do:
      "Read youth-safe nutrition tips and today's check for an activity slug (futbol, fitness, satranc, …). No calories or diet language."

  defp tool_description("skill_path_nutrition_check"),
    do: "Toggle one daily nutrition check item for an activity catalog."

  defp tool_description("skill_path_nutrition_note"),
    do: "Save today's activity nutrition check as a short tagged note."

  defp tool_description("coach_roster_get"),
    do: "Get or create the group notebook. Default activity_slug futbol."

  defp tool_description("coach_roster_update"),
    do: "Rename the group or set the owner role label."

  defp tool_description("coach_member_list"),
    do: "List group members with homework progress. Optional activity_slug."

  defp tool_description("coach_member_add"),
    do: "Add one member or paste one name per line. Optional role."

  defp tool_description("coach_assignment_give"),
    do: "Give homework to the whole group or selected members."

  defp tool_description("coach_assignment_list"),
    do: "List homework batches and per-member status."

  defp tool_description("coach_assignment_status"),
    do: "Set assignment status: pending, done, or struggled."

  defp tool_description("coach_progress"),
    do: "Read group progress summary for an activity_slug."

  defp tool_description("coach_invite_preview"),
    do: "Preview a shareable group invite code."

  defp tool_description("coach_invite_join"),
    do: "Join a group with an invite code, name, and role."

  defp tool_description("activity_submission_list"),
    do:
      "List Gelişim Yolu drill submissions for any activity (futbol, fitness, yoga, satranc). Default status=open (pending + ai_requested). Returns media metadata, never raw secrets."

  defp tool_description("activity_submission_get"),
    do: "Read one drill submission by id, including media kind, URL and review fields."

  defp tool_description("activity_submission_create"),
    do: "Create a drill submission with a YouTube/Shorts URL. Phone uploads stay in the app."

  defp tool_description("activity_submission_request_ai"),
    do: "Mark a pending submission as ai_requested so an external agent can review it."

  defp tool_description("activity_submission_review"),
    do:
      "Review a submission. decision approved|retry_needed, stars 1..3, feedback, reviewer_role antrenor|veli|ogretmen|kaptan|arkadas|ai. Approval updates mastery and writes a short activity note."

  defp tool_description(name), do: "NOTINGEN workspace tool #{name}"
end
