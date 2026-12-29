defmodule EAnyPanelWeb.ConnectorsLive do
  @moduledoc "Bağla — core always on; extras opt-in for later expansion."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Connectors

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: gettext("Connect · Apps"),
       items: Connectors.list_for(user.id),
       mcp_url: mcp_url()
     )}
  end

  defp mcp_url do
    base =
      Application.get_env(:e_any_panel, EAnyPanelWeb.Endpoint)
      |> Keyword.get(:url, [])
      |> then(fn url ->
        host = Keyword.get(url, :host, "notingen.com")
        scheme = Keyword.get(url, :scheme, "https")
        port = Keyword.get(url, :port)

        cond do
          scheme == "https" and port in [nil, 443] -> "#{scheme}://#{host}"
          scheme == "http" and port in [nil, 80] -> "#{scheme}://#{host}"
          is_integer(port) -> "#{scheme}://#{host}:#{port}"
          true -> "#{scheme}://#{host}"
        end
      end)

    base <> "/mcp"
  end

  def handle_event("toggle", %{"kind" => kind}, socket) do
    user_id = socket.assigns.current_user.id

    if Connectors.core?(kind) do
      {:noreply, put_flash(socket, :info, gettext("Core connectors stay on"))}
    else
      current = Enum.find(socket.assigns.items, &(&1.kind == kind))
      next = if current && current.status in ~w(on linked), do: "off", else: "on"

      case Connectors.set_status(user_id, kind, next) do
        {:ok, :core_always_on} ->
          {:noreply, put_flash(socket, :info, gettext("Core connectors stay on"))}

        {:ok, _} ->
          {:noreply, assign(socket, items: Connectors.list_for(user_id))}

        _ ->
          {:noreply, put_flash(socket, :error, gettext("Could not update"))}
      end
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="connectors"
      title={@page_title}
      show_fab={false}
    >
      <section id="connectors-page" class="grid gap-4">
        <div>
          <p class="text-sm font-semibold text-primary">{gettext("Connect")}</p>
          <h1 class="text-2xl font-bold">{gettext("What should be on?")}</h1>
          <p class="mt-1 text-sm opacity-70">
            {gettext(
              "Default: Notes, Messaging, Password vault, Approvals (inside messages). Everything else comes later."
            )}
          </p>
        </div>

        <section id="chatgpt-mcp-connect" class="ntg-composer grid gap-3">
          <div>
            <p class="ntg-kicker">ChatGPT</p>
            <h2 class="text-lg font-semibold">{gettext("Add as MCP")}</h2>
            <p class="mt-1 text-sm opacity-70">
              {gettext(
                "ChatGPT desktop → Settings → Plugins → MCPs → Add → Streamable HTTP. This is your private MCP server, not a directory app like Gmail."
              )}
            </p>
          </div>

          <div>
            <p class="text-xs font-semibold opacity-60">{gettext("1. URL")}</p>
            <input
              id="mcp-server-url"
              class="input input-bordered mt-1 w-full font-mono text-xs"
              readonly
              value={@mcp_url}
            />
          </div>

          <div>
            <p class="text-xs font-semibold opacity-60">{gettext("2. Bearer token")}</p>
            <p class="mt-1 text-sm opacity-80">
              <.link class="link" navigate={~p"/admin/api-tokens"}>{gettext("API keys")}</.link>
              {gettext("— name: chatgpt, scope: vault,cards,write. Copy the eany_… value once.")}
            </p>
          </div>

          <ol class="list-decimal space-y-1 pl-5 text-sm opacity-80">
            <li>
              {gettext("ChatGPT desktop → Plugins →")} <strong>{gettext("MCPs")}</strong>
              → <strong>{gettext("Add")}</strong>
            </li>
            <li>{gettext("Type:")} <strong>Streamable HTTP</strong></li>
            <li>{gettext("URL: the address above")}</li>
            <li>
              {gettext("Authentication: Bearer / Authorization header →")}
              <code>Bearer eany_…</code>
            </li>
            <li>{gettext("Save → Restart → check with")} <code>/mcp</code> {gettext("in chat")}</li>
            <li>{gettext("Test: “Save a note titled ChatGPT trial in NOTINGEN”")}</li>
          </ol>

          <p class="text-xs opacity-60">
            {gettext(
              "Password tools only ask for approval; they never return a plaintext password to the model. The live panel must be open."
            )}
          </p>
          <p class="text-sm">
            <.link id="bots-guide-link" class="link" navigate={~p"/admin/notingen/botlar"}>
              Botlar · MCP · CLI · Skill
            </.link>
          </p>
        </section>

        <div id="connectors-core" class="grid gap-2">
          <p class="text-xs font-semibold uppercase tracking-wide opacity-60">{gettext("Core")}</p>
          <article
            :for={item <- Enum.filter(@items, & &1.core?)}
            id={"connector-" <> item.kind}
            class="ntg-list-card"
          >
            <div class="flex items-start justify-between gap-3">
              <div>
                <p class="font-semibold">{connector_label(item.kind)}</p>
                <p class="mt-1 text-sm opacity-70">{connector_blurb(item.kind)}</p>
              </div>
              <span class="badge badge-primary">{gettext("On")}</span>
            </div>
          </article>
        </div>

        <div id="connectors-optional" class="grid gap-2">
          <p class="text-xs font-semibold uppercase tracking-wide opacity-60">
            {gettext("Expand later")}
          </p>
          <article
            :for={item <- Enum.reject(@items, & &1.core?)}
            id={"connector-" <> item.kind}
            class="ntg-list-card"
          >
            <div class="flex items-start justify-between gap-3">
              <div>
                <p class="font-semibold">{connector_label(item.kind)}</p>
                <p class="mt-1 text-sm opacity-70">{connector_blurb(item.kind)}</p>
              </div>
              <button
                type="button"
                id={"connector-toggle-" <> item.kind}
                class={[
                  "btn btn-sm min-h-11",
                  item.status in ~w(on linked) && "btn-primary",
                  item.status not in ~w(on linked) && "btn-outline"
                ]}
                phx-click="toggle"
                phx-value-kind={item.kind}
              >
                {if item.status in ~w(on linked), do: gettext("On"), else: gettext("Connect")}
              </button>
            </div>
          </article>
        </div>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp connector_label("notes"), do: gettext("Notes")
  defp connector_label("messaging"), do: gettext("Messaging")
  defp connector_label("vault"), do: gettext("Password vault")
  defp connector_label("approvals"), do: gettext("Approvals")
  defp connector_label("chatgpt"), do: "ChatGPT"
  defp connector_label("grok"), do: "Grok"
  defp connector_label("claude"), do: "Claude / Cursor"
  defp connector_label("agentandbot"), do: "agentandbot"
  defp connector_label("sap"), do: "SAP / ERP"
  defp connector_label("crm"), do: "CRM"
  defp connector_label("bitwarden"), do: "Bitwarden"
  defp connector_label("feed"), do: gettext("Feed")
  defp connector_label("match"), do: gettext("Match")
  defp connector_label(_), do: gettext("Connect")

  defp connector_blurb("notes"), do: gettext("Personal notes and templates")
  defp connector_blurb("messaging"), do: gettext("Chat + approval cards")
  defp connector_blurb("vault"), do: gettext("Local vault + Vaultwarden link")

  defp connector_blurb("approvals"),
    do: gettext("Inside messages; Approvals is the backup screen")

  defp connector_blurb("chatgpt"),
    do: gettext("Desktop Plugins → MCPs → Streamable HTTP")

  defp connector_blurb("grok"), do: gettext("Coming later")
  defp connector_blurb("claude"), do: gettext("MCP skill — coming later")
  defp connector_blurb("agentandbot"), do: gettext("Execution fabric — coming later")
  defp connector_blurb("sap"), do: gettext("Business process approvals — coming later")
  defp connector_blurb("crm"), do: gettext("Coming later")
  defp connector_blurb("bitwarden"), do: gettext("Deep integration — coming later")
  defp connector_blurb("feed"), do: gettext("Social feed — turn on later")
  defp connector_blurb("match"), do: gettext("Turn on later")
  defp connector_blurb(_), do: ""
end
