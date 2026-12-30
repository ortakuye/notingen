defmodule EAnyPanelWeb.CaseTrack do
  @moduledoc "Compact SAP access / support strip on a tracked note."
  use EAnyPanelWeb, :html

  alias EAnyPanel.Content.CaseTrack

  attr :note, :map, required: true
  attr :revisions, :list, default: []

  def panel(assigns) do
    note = assigns.note
    body = note.body || ""

    assigns =
      assigns
      |> assign(:pending, CaseTrack.pending_step(body))
      |> assign(:history, CaseTrack.last_history(body))
      |> assign(:fee, CaseTrack.fee_decision(body))
      |> assign(:source, note.url || CaseTrack.source_from_body(body))
      |> assign(:status, note.status || "open")

    ~H"""
    <section id="case-track" class="ntg-case-track mt-3">
      <p class="text-xs font-semibold uppercase tracking-wide opacity-60">
        {gettext("SAP access / support")}
      </p>

      <div id="case-status" class="mt-2 flex flex-wrap gap-2">
        <button
          id="case-status-open"
          type="button"
          class={["ntg-chip-btn", @status == "open" && "is-active"]}
          phx-click="set_note_status"
          phx-value-status="open"
        >
          {gettext("Open")}
        </button>
        <button
          id="case-status-waiting"
          type="button"
          class={["ntg-chip-btn", @status == "waiting" && "is-active"]}
          phx-click="set_note_status"
          phx-value-status="waiting"
        >
          {gettext("Waiting")}
        </button>
        <button
          id="case-status-done"
          type="button"
          class={["ntg-chip-btn", @status == "done" && "is-active"]}
          phx-click="set_note_status"
          phx-value-status="done"
        >
          {gettext("Closed")}
        </button>
      </div>

      <form id="case-source-form" class="mt-3 grid gap-1" phx-submit="set_note_source">
        <label class="text-xs opacity-70" for="case-source-url">{gettext("Source link")}</label>
        <div class="flex min-w-0 gap-2">
          <input
            id="case-source-url"
            type="url"
            name="url"
            value={@source || ""}
            class="ntg-tags-input min-w-0 flex-1"
            placeholder="https://"
            autocomplete="off"
          />
          <button id="case-source-save" type="submit" class="ntg-chip-btn">
            {gettext("Save")}
          </button>
        </div>
        <p class="text-xs opacity-60">
          {gettext("Public ticket or portal link only. No passwords, tokens, or activation links.")}
        </p>
        <a
          :if={@source}
          id="case-source-open"
          href={@source}
          target="_blank"
          rel="noopener noreferrer"
          class="text-xs underline"
        >
          {gettext("Open source")}
        </a>
      </form>

      <dl class="mt-3 grid gap-2 text-sm">
        <div id="case-pending-step">
          <dt class="text-xs opacity-60">{gettext("Pending step")}</dt>
          <dd>{@pending || gettext("None")}</dd>
        </div>
        <div id="case-history">
          <dt class="text-xs opacity-60">{gettext("History")}</dt>
          <dd>{@history || gettext("None")}</dd>
        </div>
        <div id="case-fee-decision">
          <dt class="text-xs opacity-60">{gettext("Fee / decision")}</dt>
          <dd>{@fee || gettext("None")}</dd>
        </div>
      </dl>

      <div :if={@revisions != []} id="note-revisions" class="mt-3">
        <p class="text-xs opacity-60">{gettext("Saved copies")}</p>
        <ul class="mt-1 grid gap-1">
          <li :for={rev <- @revisions} id={"note-revision-#{rev.rev}"} class="flex items-center gap-2">
            <span class="text-xs opacity-70">r{rev.rev}</span>
            <button
              type="button"
              class="ntg-chip-btn"
              id={"note-revision-restore-#{rev.rev}"}
              phx-click="restore_note_revision"
              phx-value-rev={rev.rev}
            >
              {gettext("Restore")}
            </button>
          </li>
        </ul>
      </div>
    </section>
    """
  end
end
