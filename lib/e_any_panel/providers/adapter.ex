defmodule EAnyPanel.Providers.Adapter do
  @moduledoc "Behaviour for native and external capability providers."

  @callback id() :: String.t()
  @callback label() :: String.t()
  @callback capabilities() :: [String.t()]
  @callback operations() :: [atom()]
  @callback handle(user_id :: integer(), operation :: atom(), args :: map(), meta :: map()) ::
              {:ok, term()} | {:error, term()}
end
