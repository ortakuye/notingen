defmodule EAnyPanel.SkillPath.Nutrition.Catalog do
  @moduledoc """
  Activity nutrition catalog contract. New sports plug in as data:
  slug, pack mapping, tip cards, daily checks, and optional path hints.
  """

  @callback activity_slug() :: String.t()
  @callback spec() :: map()
end
