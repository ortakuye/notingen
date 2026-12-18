defmodule EAnyPanelWeb.SloganChip do
  @moduledoc """
  Renders a slogan with an icon and a plain-language gloss.

  Wordplay alone is forbidden in UI — always pair with icon + gloss.
  See `docs/NOTINGEN-SLOGAN-BANK.md`.

  Slogan names that read as English stay as-is in every locale.
  Gloss text goes through Gettext so TR-only jokes stay in `tr`.
  """
  use Phoenix.Component
  use Gettext, backend: EAnyPanelWeb.Gettext

  import EAnyPanelWeb.CoreComponents

  @catalog %{
    "matters" => %{
      slogan: "NOTINGEN matters",
      icon: "hero-sparkles"
    },
    "forest" => %{
      slogan: "NOTINGEN Forest",
      icon: "hero-globe-alt"
    },
    "self-save" => %{
      slogan: "Hardwired to Self-Save",
      icon: "hero-arrow-down-tray"
    },
    "roam" => %{
      slogan: "Wherever I May Roam",
      icon: "hero-device-phone-mobile"
    },
    "restore" => %{
      slogan: "Seek & Restore",
      icon: "hero-arrow-uturn-left"
    },
    "deadline" => %{
      slogan: "Creeping Deadline",
      icon: "hero-bell-alert"
    },
    "unforgotten" => %{
      slogan: "The Unforgotten",
      icon: "hero-bookmark"
    },
    "master" => %{
      slogan: "Master of Notes",
      icon: "hero-command-line"
    },
    "lightning" => %{
      slogan: "Write the Lightning",
      icon: "hero-bolt"
    },
    "merry" => %{
      slogan: "Merry Notes",
      icon: "hero-share"
    },
    "personal" => %{
      slogan: "Notingen personal",
      icon: "hero-lock-closed"
    },
    "notstradamus" => %{
      slogan: "Notstradamus",
      icon: "hero-eye"
    },
    "notella" => %{
      slogan: "Notella",
      icon: "hero-pencil-square"
    },
    "empty-search" => %{
      slogan: "404: Notingen found",
      icon: "hero-magnifying-glass"
    },
    "empty-note" => %{
      slogan: "Notingen to see here",
      icon: "hero-document"
    },
    "empty-todos" => %{
      slogan: "Notingen 2 do",
      icon: "hero-check-circle"
    }
  }

  attr :id, :string, required: true
  attr :name, :string, required: true, doc: "Catalog key, e.g. merry, forest, notella"
  attr :class, :any, default: nil
  attr :compact, :boolean, default: false

  def chip(assigns) do
    entry = Map.fetch!(@catalog, assigns.name)
    gloss = gloss_for(assigns.name)

    assigns =
      assigns
      |> assign(:entry, entry)
      |> assign(:gloss, gloss)

    ~H"""
    <span
      id={@id}
      class={[
        "inline-flex items-center gap-2",
        @compact && "gap-1.5",
        @class
      ]}
      title={@gloss}
    >
      <.icon name={@entry.icon} class={if(@compact, do: "size-4 shrink-0", else: "size-5 shrink-0")} />
      <span class="min-w-0">
        <span class="font-semibold leading-tight">{@entry.slogan}</span>
        <span :if={!@compact} class="mt-0.5 block text-xs opacity-70">{@gloss}</span>
        <span :if={@compact} class="sr-only">{@gloss}</span>
      </span>
    </span>
    """
  end

  def catalog, do: @catalog

  # Gloss msgids are English; TR (and others) override in PO files.
  defp gloss_for("matters"), do: gettext("Our motto")
  defp gloss_for("forest"), do: gettext("Spaces under one canopy")
  defp gloss_for("self-save"), do: gettext("Auto-save")
  defp gloss_for("roam"), do: gettext("Sync across devices")
  defp gloss_for("restore"), do: gettext("Recover deleted notes")
  defp gloss_for("deadline"), do: gettext("Upcoming due reminders")
  defp gloss_for("unforgotten"), do: gettext("Notes that stay")
  defp gloss_for("master"), do: gettext("Power editor")
  defp gloss_for("lightning"), do: gettext("Capture fast")
  defp gloss_for("merry"), do: gettext("Shared notes")
  defp gloss_for("personal"), do: gettext("Locked / private")

  defp gloss_for("notstradamus"), do: gettext("Note tomorrow today")
  defp gloss_for("notella"), do: gettext("Spread notes here — not on toast")

  defp gloss_for("empty-search"), do: gettext("No search results")
  defp gloss_for("empty-note"), do: gettext("Empty note")
  defp gloss_for("empty-todos"), do: gettext("No todos yet")
end
