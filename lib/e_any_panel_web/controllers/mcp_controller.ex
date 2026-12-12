defmodule EAnyPanelWeb.MCPController do
  @moduledoc """
  JSON-RPC MCP-style tool endpoint for humans and AI clients.
  Auth: Bearer API token. vault_request never returns secrets.
  """

  use EAnyPanelWeb, :controller

  alias EAnyPanel.{Cards, Providers, Reminders}
  alias EAnyPanel.Cards.Capability
  alias EAnyPanel.Audit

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

    if method in @tools and scope_allows?(token, method) do
      case dispatch(user.id, method, args, meta) do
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
    else
      conn
      |> put_status(:bad_request)
      |> json(%{
        jsonrpc: "2.0",
        id: id,
        error: %{code: -32601, message: "Method not found or scope denied: #{method}"}
      })
    end
  end

  def tools(conn, _params) do
    json(conn, %{
      tools:
        Enum.map(@tools, fn name ->
          %{name: name, description: tool_description(name)}
        end)
    })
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
    case Reminders.create(user_id, %{
           "title" => args["title"] || args["text"],
           "body" => args["body"],
           "due_at" => args["due_at"],
           "recurrence" => args["recurrence"] || "none"
         }) do
      {:ok, reminder} ->
        _ =
          Providers.dispatch(
            user_id,
            "task",
            :create,
            %{"text" => reminder.title, "due_at" => args["due_at"]},
            meta
          )

        Audit.log(user_id, "reminder_create", "reminder", reminder.id, meta, %{})
        {:ok, %{id: reminder.id, title: reminder.title, due_at: reminder.due_at}}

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
      scopes == [] or "*" in scopes -> true
      method in scopes -> true
      String.starts_with?(method, "card_") and "cards" in scopes -> true
      String.starts_with?(method, "memory_") and "memory" in scopes -> true
      String.starts_with?(method, "task_") and "tasks" in scopes -> true
      method in ~w(vault_request vault_status) and "vault" in scopes -> true
      method in ~w(note_save bookmark_save reminder_create) and "write" in scopes -> true
      method in ~w(provider_list capability_list) -> true
      true -> false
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
      "NOTINGEN: request secret use/reveal or human approval. Optional approver_ids + required_approvals + source_system. Returns id only — never the secret. Humans approve in Mesajlar / Onaylar."

  defp tool_description("vault_status"),
    do: "NOTINGEN: poll vault_request status. Never returns secret values."

  defp tool_description("memory_save"),
    do: "Save a non-secret memory item for later recall across AI clients."

  defp tool_description(name), do: "NOTINGEN workspace tool #{name}"
end
