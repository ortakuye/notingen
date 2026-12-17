defmodule EAnyPanel.Providers.NativeTasks do
  @behaviour EAnyPanel.Providers.Adapter

  alias EAnyPanel.{Audit, Content}

  def id, do: "native.tasks"
  def label, do: "Native Tasks"
  def capabilities, do: ["task", "checklist", "reminder"]
  def operations, do: [:create, :complete, :list]

  def handle(user_id, :create, args, meta) do
    text = args["text"] || args["title"] || ""
    due = parse_due(args["due_at"])

    case Content.add_todo(user_id, text, due, args["body"] || "") do
      {:ok, block} ->
        Audit.log(user_id, "task_create", "block", block.id, meta, %{text: text})
        {:ok, %{id: block.id, text: text, due_at: block.due_at, checked: block.checked}}

      error ->
        error
    end
  end

  def handle(user_id, :complete, %{"id" => id}, meta) do
    case Content.complete_block(user_id, id) do
      {:ok, block} ->
        Audit.log(user_id, "task_complete", "block", block.id, meta, %{checked: block.checked})
        {:ok, %{id: block.id, checked: block.checked}}

      error ->
        error
    end
  end

  def handle(user_id, :list, _args, _meta) do
    {:ok,
     Content.list_view(user_id, "todos")
     |> Enum.map(fn b ->
       %{id: b.id, text: Map.get(b.attrs || %{}, "text"), due_at: b.due_at, checked: b.checked}
     end)}
  end

  def handle(_user_id, _op, _args, _meta), do: {:error, :unsupported_operation}

  defp parse_due(nil), do: nil
  defp parse_due(%DateTime{} = dt), do: dt

  defp parse_due(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end
end
