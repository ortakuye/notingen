defmodule EAnyPanel.Providers.NativeMemory do
  @behaviour EAnyPanel.Providers.Adapter

  alias EAnyPanel.{Audit, Memory}

  def id, do: "native.memory"
  def label, do: "Native AI Memory"
  def capabilities, do: ["memory"]
  def operations, do: [:save, :recall]

  def handle(user_id, :save, args, meta) do
    case Memory.save(user_id, args, meta) do
      {:ok, item} ->
        Audit.log(user_id, "memory_save", "memory", item.id, meta, %{
          sensitivity: item.sensitivity
        })

        {:ok, Memory.to_public(item)}

      error ->
        error
    end
  end

  def handle(user_id, :recall, args, meta) do
    items = Memory.recall(user_id, args["query"] || "", args)
    Audit.log(user_id, "memory_recall", "memory", nil, meta, %{count: length(items)})
    {:ok, Enum.map(items, &Memory.to_public/1)}
  end

  def handle(_user_id, _op, _args, _meta), do: {:error, :unsupported_operation}
end
