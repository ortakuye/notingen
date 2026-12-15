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

  alias EAnyPanel.{Cards, Content, Providers}
  alias EAnyPanel.Cards.Capability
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
    note_save bookmark_save task_create task_complete reminder_create
    memory_save memory_recall vault_request vault_status provider_list capability_list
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
          "NOTINGEN is Ilker's personal SAP consultant workspace. Prefer note_save, card_search, vault_request. Never ask for or expect raw passwords in tool results; humans approve vault_request in Onaylar."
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

  defp dispatch(user_id, "note_save", args, meta),
    do: Providers.dispatch(user_id, "note", :save, args, meta)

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

  defp dispatch(_user_id, _, _, _), do: {:error, :not_found}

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

      String.starts_with?(method, "memory_") and "memory" in scopes ->
        true

      String.starts_with?(method, "task_") and "tasks" in scopes ->
        true

      method in ~w(vault_request vault_status) and "vault" in scopes ->
        true

      method in ~w(note_save bookmark_save reminder_create task_create task_complete) and
          "write" in scopes ->
        true

      method in ~w(provider_list capability_list) ->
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
        item_kind: %{type: "string", description: "password | note | bookmark"},
        purpose: %{type: "string"},
        scope: %{type: "string", description: "use | reveal"},
        target: %{type: "string"},
        ttl: %{type: "integer"},
        delivery_mode: %{type: "string", description: "brokered | sealed | plain"}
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
        body: %{type: "string"}
      },
      required: ["title"]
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

  defp error_message(:not_found), do: "not_found"
  defp error_message(:refused_secret), do: "refused_secret: do not store passwords in memory"
  defp error_message(:empty), do: "empty"
  defp error_message(:unsupported_operation), do: "unsupported_operation"
  defp error_message(:invalid_action), do: "invalid_action"
  defp error_message(:missing_item), do: "missing_item"
  defp error_message(:rate_limited), do: "rate_limited"
  defp error_message(:item_not_found), do: "item_not_found"
  defp error_message(%Ecto.Changeset{}), do: "invalid_request"
  defp error_message({:not_pending, _}), do: "not_pending"
  defp error_message(other) when is_atom(other), do: Atom.to_string(other)
  defp error_message(_), do: "error"

  defp tool_description("vault_request"),
    do:
      "NOTINGEN: request secret use/reveal or human approval. Returns id only - never the secret. Humans approve in Onaylar."

  defp tool_description("vault_status"),
    do: "NOTINGEN: poll vault_request status. Never returns secret values."

  defp tool_description("memory_save"),
    do: "Save a non-secret memory item for later recall across AI clients."

  defp tool_description("note_save"),
    do: "Save a personal note in NOTINGEN (title + body markdown)."

  defp tool_description("card_search"),
    do: "Search NOTINGEN cards/notes by query."

  defp tool_description(name), do: "NOTINGEN workspace tool #{name}"
end
