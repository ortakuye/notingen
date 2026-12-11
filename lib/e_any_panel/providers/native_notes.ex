defmodule EAnyPanel.Providers.NativeNotes do
  @behaviour EAnyPanel.Providers.Adapter

  alias EAnyPanel.Cards

  def id, do: "native.notes"
  def label, do: "Native Notes"
  def capabilities, do: ["note", "markdown"]
  def operations, do: [:create, :read, :update, :delete, :search, :save]

  def handle(user_id, :create, args, meta), do: Cards.create(user_id, args, meta)
  def handle(user_id, :save, args, meta), do: Cards.create(user_id, args, meta)
  def handle(user_id, :read, %{"id" => id}, _meta), do: Cards.read(user_id, id)

  def handle(user_id, :update, %{"id" => id} = args, meta),
    do: Cards.update(user_id, id, args, meta)

  def handle(user_id, :delete, %{"id" => id}, meta), do: Cards.delete(user_id, id, meta)
  def handle(user_id, :search, args, _meta), do: {:ok, Cards.search(user_id, args["query"] || "")}
  def handle(_user_id, _op, _args, _meta), do: {:error, :unsupported_operation}
end
