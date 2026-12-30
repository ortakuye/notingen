defmodule EAnyPanel.Capabilities do
  @moduledoc """
  Opt-in module registry. Default UI stays a clean note app; advanced
  capabilities appear only after the owner turns them on.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Capabilities.UserCapability

  @modules [
    EAnyPanel.Capabilities.Modules.LiveTriggers,
    EAnyPanel.Capabilities.Modules.GuestApprovals,
    EAnyPanel.Capabilities.Modules.ErpWebhooks,
    EAnyPanel.Capabilities.Modules.EmergencyVault,
    EAnyPanel.Capabilities.Modules.NodeingenProofs,
    EAnyPanel.Capabilities.Modules.SkillPath,
    EAnyPanel.Capabilities.Modules.Akis,
    EAnyPanel.Capabilities.Modules.Blog,
    EAnyPanel.Capabilities.Modules.Sources
  ]

  def modules, do: @modules

  def catalog do
    Enum.map(@modules, fn mod ->
      %{
        id: mod.id(),
        label: mod.label(),
        blurb: mod.blurb(),
        default_enabled?: mod.default_enabled?()
      }
    end)
  end

  def known?(kind) when is_binary(kind), do: Enum.any?(@modules, &(&1.id() == kind))
  def known?(_), do: false

  def list_for(user_id) do
    rows =
      Repo.all(from c in UserCapability, where: c.user_id == ^user_id)
      |> Map.new(&{&1.kind, &1})

    Enum.map(catalog(), fn item ->
      row = Map.get(rows, item.id)
      status = if row, do: row.status, else: "off"

      Map.merge(item, %{
        status: status,
        enabled?: status == "on",
        config: (row && row.config) || %{}
      })
    end)
  end

  def enabled?(user_id, kind) when is_integer(user_id) and is_binary(kind) do
    case Repo.get_by(UserCapability, user_id: user_id, kind: kind) do
      %{status: "on"} -> true
      _ -> false
    end
  end

  def enabled?(_, _), do: false

  def enable(user_id, kind), do: set_status(user_id, kind, "on")
  def disable(user_id, kind), do: set_status(user_id, kind, "off")

  def set_status(user_id, kind, status)
      when is_integer(user_id) and is_binary(kind) and status in ~w(on off) do
    if known?(kind) do
      row =
        case Repo.get_by(UserCapability, user_id: user_id, kind: kind) do
          nil -> %UserCapability{user_id: user_id}
          existing -> existing
        end

      row
      |> UserCapability.changeset(%{kind: kind, status: status})
      |> Repo.insert_or_update()
    else
      {:error, :unknown_capability}
    end
  end

  def set_status(_, _, _), do: {:error, :invalid}

  def require_enabled(user_id, kind) do
    if enabled?(user_id, kind), do: :ok, else: {:error, :capability_disabled}
  end

  @doc """
  Main-menu destinations for every registered module.

  A module may return several items (for example Futbol and Fitness).
  New modules appear automatically when they implement `nav_specs/0`
  or fall back to the Modules page.
  """
  def nav_specs do
    Enum.flat_map(@modules, &module_nav_specs/1)
  end

  @doc "Nav items for modules the owner has turned on. Empty when all are off."
  def enabled_nav_items(user_id) when is_integer(user_id) do
    enabled_ids =
      user_id
      |> list_for()
      |> Enum.filter(& &1.enabled?)
      |> MapSet.new(& &1.id)

    Enum.filter(nav_specs(), &MapSet.member?(enabled_ids, &1.capability))
  end

  def enabled_nav_items(_), do: []

  defp module_nav_specs(mod) do
    if function_exported?(mod, :nav_specs, 0) do
      Enum.map(mod.nav_specs(), &normalize_nav_spec(&1, mod))
    else
      [default_nav_spec(mod)]
    end
  end

  defp normalize_nav_spec(spec, mod) when is_map(spec) do
    %{
      id: spec.id,
      capability: spec[:capability] || mod.id(),
      label: spec.label,
      href: spec.href,
      icon: spec[:icon] || "hero-squares-2x2",
      keywords: spec[:keywords] || "#{spec.label} #{mod.id()}"
    }
  end

  defp default_nav_spec(mod) do
    %{
      id: mod.id(),
      capability: mod.id(),
      label: mod.label(),
      href: "/admin/notingen/moduller",
      icon: "hero-squares-2x2",
      keywords: "#{mod.label()} #{mod.id()} modul"
    }
  end
end
