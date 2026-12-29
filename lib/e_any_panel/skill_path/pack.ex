defmodule EAnyPanel.SkillPath.Pack do
  @moduledoc """
  Discipline / skill pack contract. Core engine reads this schema only.
  Football, chess, gaming, music packs plug in as data.
  """

  @callback id() :: String.t()
  @callback spec() :: map()
end
