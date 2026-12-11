defmodule Mix.Tasks.Notingen.OnenoteProbe do
  @moduledoc """
  On-demand Microsoft Graph OneNote read probe for NOTINGEN.

  Does not write to OneNote, Drive, or hub_entries.

  Auth options (first match wins):
  1. MICROSOFT_GRAPH_ACCESS_TOKEN
  2. Device code via MICROSOFT_GRAPH_CLIENT_ID (tenant default: consumers)

  Usage:
      mix notingen.onenote_probe
  """
  use Mix.Task
  alias EAnyPanel.Integrations.OneNote

  @shortdoc "Probe OneNote Graph read access for NOTINGEN pages"

  @impl Mix.Task
  def run(_args) do
    Application.ensure_all_started(:req)
    Application.ensure_all_started(:jason)

    case OneNote.resolve_token() do
      {:ok, token} ->
        run_probe(token)

      {:error, :not_configured} ->
        Mix.shell().error("""
        OneNote Graph is not configured.
        Set MICROSOFT_GRAPH_ACCESS_TOKEN (one-shot) or MICROSOFT_GRAPH_CLIENT_ID (device code).
        Do not commit tokens. See docs/NOTINGEN.md.
        """)

        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Token resolve failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp run_probe(token) do
    Mix.shell().info("Listing notebooks...")

    case OneNote.list_notebooks(token) do
      {:ok, notebooks} ->
        Enum.each(notebooks, fn nb ->
          Mix.shell().info("- #{nb["displayName"]} (#{nb["id"]})")
        end)

      {:error, reason} ->
        Mix.shell().error("notebooks failed: #{inspect(reason)}")
    end

    Mix.shell().info("\nReading mapped daily pages...")

    Enum.each(OneNote.default_probe_pages(), fn page ->
      Mix.shell().info("\n## #{page.name} — #{page.title}")

      case OneNote.get_page_content(token, page.page_id) do
        {:ok, html} ->
          Mix.shell().info(OneNote.html_preview(html, 400))

        {:error, reason} ->
          Mix.shell().error("page read failed: #{inspect(reason)}")
      end
    end)

    Mix.shell().info("\nProbe finished. No writes were performed.")
  end
end
