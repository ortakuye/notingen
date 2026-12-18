defmodule EAnyPanelWeb.SloganChip do
  @moduledoc """
  Renders a slogan with an icon and a plain-language gloss.

  Wordplay alone is forbidden in UI — always pair with icon + gloss.
  See `docs/NOTINGEN-SLOGAN-BANK.md`.
  """
  use Phoenix.Component
  use Gettext, backend: EAnyPanelWeb.Gettext

  import EAnyPanelWeb.CoreComponents

  @catalog %{
    "matters" => %{
      slogan: "NOTINGEN matters",
      gloss: "Our motto",
      icon: "hero-sparkles"
    },
    "forest" => %{
      slogan: "NOTINGEN Forest",
      gloss: "Spaces under one canopy",
      icon: "hero-globe-alt"
    },
    "self-save" => %{
      slogan: "Hardwired to Self-Save",
      gloss: "Auto-save",
      icon: "hero-arrow-down-tray"
    },
    "roam" => %{
      slogan: "Wherever I May Roam",
      gloss: "Sync across devices",
      icon: "hero-device-phone-mobile"
    },
    "restore" => %{
      slogan: "Seek & Restore",
      gloss: "Recover deleted notes",
      icon: "hero-arrow-uturn-left"
    },
    "deadline" => %{
      slogan: "Creeping Deadline",
      gloss: "Upcoming due reminders",
      icon: "hero-bell-alert"
    },
    "unforgotten" => %{
      slogan: "The Unforgotten",
      gloss: "Notes that stay",
      icon: "hero-bookmark"
    },
    "master" => %{
      slogan: "Master of Notes",
      gloss: "Power editor",
      icon: "hero-command-line"
    },
    "lightning" => %{
      slogan: "Write the Lightning",
      gloss: "Capture fast",
      icon: "hero-bolt"
    },
    "merry" => %{
      slogan: "Merry Notes",
      gloss: "Shared notes",
      icon: "hero-share"
    },
    "personal" => %{
      slogan: "Notingen personal",
      gloss: "Locked / private",
      icon: "hero-lock-closed"
    },
    "empty-search" => %{
      slogan: "404: Notingen found",
      gloss: "No search results",
      icon: "hero-magnifying-glass"
    },
    "empty-note" => %{
      slogan: "Notingen to see here",
      gloss: "Empty note",
      icon: "hero-document"
    },
    "empty-todos" => %{
      slogan: "Notingen 2 do",
      gloss: "No todos yet",
      icon: "hero-check-circle"
    }
  }

  attr :id, :string, required: true
  attr :name, :string, required: true, doc: "Catalog key, e.g. merry, forest, self-save"
  attr :class, :any, default: nil
  attr :compact, :boolean, default: false

  def chip(assigns) do
    entry = Map.fetch!(@catalog, assigns.name)
    assigns = assign(assigns, :entry, entry)

    ~H"""
    <span
      id={@id}
      class={[
        "inline-flex items-center gap-2",
        @compact && "gap-1.5",
        @class
      ]}
      title={@entry.gloss}
    >
      <.icon name={@entry.icon} class={if(@compact, do: "size-4 shrink-0", else: "size-5 shrink-0")} />
      <span class="min-w-0">
        <span class="font-semibold leading-tight">{@entry.slogan}</span>
        <span :if={!@compact} class="mt-0.5 block text-xs opacity-70">{@entry.gloss}</span>
        <span :if={@compact} class="sr-only">{@entry.gloss}</span>
      </span>
    </span>
    """
  end

  def catalog, do: @catalog
end
