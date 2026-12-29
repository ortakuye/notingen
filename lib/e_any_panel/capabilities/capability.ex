defmodule EAnyPanel.Capabilities.Capability do
  @moduledoc """
  Behaviour for opt-in NOTINGEN modules. Core notes stay on; these stay hidden
  until the owner enables them under Ben → Modüller.
  """

  @callback id() :: String.t()
  @callback label() :: String.t()
  @callback blurb() :: String.t()
  @callback default_enabled?() :: boolean()
  @callback nav_specs() :: [map()]

  @optional_callbacks nav_specs: 0
end
