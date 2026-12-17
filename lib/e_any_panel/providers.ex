defmodule EAnyPanel.Providers do
  @moduledoc """
  Provider selection for capabilities. Default is always Native.
  External adapters must declare supported operations; unsupported ones
  must not be advertised.
  """

  alias EAnyPanel.Providers.{NativeBookmarks, NativeMemory, NativeNotes, NativeTasks, NativeVault}

  @native [
    NativeNotes,
    NativeTasks,
    NativeBookmarks,
    NativeVault,
    NativeMemory
  ]

  def list do
    Enum.map(@native, fn mod ->
      %{
        id: mod.id(),
        label: mod.label(),
        capabilities: mod.capabilities(),
        operations: mod.operations(),
        kind: :native
      }
    end)
  end

  def for_capability(_user_id, capability) do
    Enum.find_value(@native, fn mod ->
      if capability in mod.capabilities(),
        do: %{id: mod.id(), label: mod.label(), module: mod}
    end) || %{id: "native.notes", label: "Native Notes", module: NativeNotes}
  end

  def dispatch(user_id, capability, operation, args, meta \\ %{}) do
    provider = for_capability(user_id, capability)

    if operation in provider.module.operations() do
      provider.module.handle(user_id, operation, args, meta)
    else
      {:error, :unsupported_operation}
    end
  end
end
