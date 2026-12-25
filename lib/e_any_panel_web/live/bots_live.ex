defmodule EAnyPanelWeb.BotsLive do
  @moduledoc "Ben → Botlar. MCP, CLI, REST, and Skill copy page. Home stays notes-only."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.AgentGuide

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Botlar")
     |> assign(:mcp_url, AgentGuide.mcp_url())
     |> assign(:mcp_json, AgentGuide.mcp_config_json())
     |> assign(:cli_snippet, AgentGuide.cli_setup_snippet())
     |> assign(:rest_snippet, AgentGuide.rest_example_snippet())
     |> assign(:skill_markdown, AgentGuide.skill_markdown())
     |> assign(:skill_url, AgentGuide.skill_url())}
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="bots"
      title="Botlar"
      show_fab={false}
    >
      <section id="bots-page" class="grid min-w-0 max-w-full gap-4 overflow-x-hidden">
        <div class="min-w-0">
          <p class="text-sm font-semibold text-primary">MCP · CLI · Skill</p>
          <h1 class="text-2xl font-bold break-words">Botlar NOTINGEN'i nasıl kullanır</h1>
          <p class="mt-1 text-sm opacity-70 break-words">
            Notlar sade kalır. Ajanlar token ile MCP, CLI veya REST kullanır.
            Şifre ve gerçek token buraya yazılmaz.
          </p>
        </div>

        <article id="bots-setup" class="ntg-list-card grid min-w-0 max-w-full gap-2">
          <h2 class="text-lg font-semibold">1 · Anahtar</h2>
          <p class="text-sm opacity-80 break-words">
            <.link class="link" navigate={~p"/admin/api-tokens"}>API anahtarları</.link>
            sayfasında token oluştur. Önerilen kapsam: <code class="break-all">vault,cards,write</code>.
            Değeri yalnızca ortam değişkenine koy: <code class="break-all">NOTINGEN_TOKEN</code>.
          </p>
        </article>

        <article id="bots-mcp" class="ntg-list-card grid min-w-0 max-w-full gap-2">
          <div class="flex min-w-0 flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
            <h2 class="text-lg font-semibold">2 · MCP</h2>
            <button
              id="copy-mcp-json"
              type="button"
              class="btn btn-sm min-h-11 w-full sm:w-auto"
              phx-hook="CopyButton"
              data-copy={@mcp_json}
              data-copied-label="Kopyalandı"
            >
              MCP JSON kopyala
            </button>
          </div>
          <p class="text-sm opacity-80 break-words">
            Streamable HTTP. URL: <code class="break-all">{@mcp_url}</code>
            · Auth: <code class="break-all">Authorization: Bearer YOUR_NOTINGEN_TOKEN</code>
          </p>
          <p class="text-sm opacity-80 break-words">
            Notlar için <code>hub_note_list</code>, <code>hub_note_search</code>, <code>hub_note_read</code>, <code>hub_note_create</code>, <code>hub_note_update</code>, <code>hashtag_list</code>.
            <code>#Fikri</code>
            başlık, gövde veya tags alanında yeter.
          </p>
          <pre
            id="mcp-config-json"
            class="max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 font-mono text-xs"
            phx-no-curly-interpolation
          ><%= @mcp_json %></pre>
        </article>

        <article id="bots-cli" class="ntg-list-card grid min-w-0 max-w-full gap-2">
          <div class="flex min-w-0 flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
            <h2 class="text-lg font-semibold">3 · CLI</h2>
            <button
              id="copy-cli-commands"
              type="button"
              class="btn btn-sm min-h-11 w-full sm:w-auto"
              phx-hook="CopyButton"
              data-copy={@cli_snippet}
              data-copied-label="Kopyalandı"
            >
              CLI komutları kopyala
            </button>
          </div>
          <p class="text-sm opacity-80 break-words">
            Hafif istemci: <code class="break-all">cli/notingen</code>
            (Python 3). Rust istemci: <code class="break-all">native/notingen-cli</code>.
            İkisi de <code>NOTINGEN_URL</code>
            ve <code>NOTINGEN_TOKEN</code>
            okur.
          </p>
          <pre
            id="cli-commands"
            class="max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 font-mono text-xs"
            phx-no-curly-interpolation
          ><%= @cli_snippet %></pre>
        </article>

        <article id="bots-rest" class="ntg-list-card grid min-w-0 max-w-full gap-2">
          <div class="flex min-w-0 flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
            <h2 class="text-lg font-semibold">4 · REST</h2>
            <button
              id="copy-rest-commands"
              type="button"
              class="btn btn-sm min-h-11 w-full sm:w-auto"
              phx-hook="CopyButton"
              data-copy={@rest_snippet}
              data-copied-label="Kopyalandı"
            >
              REST örneği kopyala
            </button>
          </div>
          <p class="text-sm opacity-80 break-words">
            Hub notları: <code class="break-all">GET/POST /api/hub/notes</code>, <code class="break-all">GET/PATCH /api/hub/notes/:id</code>, <code class="break-all">GET /api/hub/hashtags</code>.
            Eski <code>/api/notes</code> dosya notları için durur.
          </p>
          <pre
            id="rest-commands"
            class="max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 font-mono text-xs"
            phx-no-curly-interpolation
          ><%= @rest_snippet %></pre>
        </article>

        <article id="bots-skill" class="ntg-list-card grid min-w-0 max-w-full gap-2">
          <div class="flex min-w-0 flex-col gap-2">
            <h2 class="text-lg font-semibold">5 · Agent Skill</h2>
            <div class="flex min-w-0 flex-wrap gap-2">
              <button
                id="copy-skill-md"
                type="button"
                class="btn btn-sm min-h-11"
                phx-hook="CopyButton"
                data-copy={@skill_markdown}
                data-copied-label="Kopyalandı"
              >
                SKILL.md kopyala
              </button>
              <a
                id="download-skill-md"
                class="btn btn-sm min-h-11"
                href={~p"/admin/notingen/botlar/skill.md"}
              >
                İndir
              </a>
              <a
                id="raw-skill-md"
                class="btn btn-ghost btn-sm min-h-11"
                href={~p"/skills/notingen/SKILL.md"}
              >
                Ham dosya
              </a>
            </div>
          </div>
          <p class="text-sm opacity-80 break-words">
            Grok Bot, Claude, ChatGPT, Cursor, Codex, Orca, Hermes bu dosyayı kullanır.
            Ham adres: <code class="break-all">{@skill_url}</code>
          </p>
          <pre
            id="skill-preview"
            class="max-h-80 max-w-full overflow-auto whitespace-pre-wrap break-words rounded-xl bg-base-200 p-3 font-mono text-xs"
            phx-no-curly-interpolation
          ><%= @skill_markdown %></pre>
        </article>

        <article id="bots-safety" class="ntg-list-card grid min-w-0 max-w-full gap-2">
          <h2 class="text-lg font-semibold">Güvenli kullanım</h2>
          <ul class="list-disc space-y-1 pl-5 text-sm opacity-80">
            <li>Token sohbete, nota veya skill dosyasına yazılmaz.</li>
            <li>Şifre MCP/CLI sonucunda dönmez. Kasa için vault_request + insan onayı.</li>
            <li>Müşteri verisi varsayılan olarak ajana kapalıdır; sen açarsan açılır.</li>
            <li>
              Adım adım dene:
              <.link class="link" navigate={~p"/admin/notingen/deneme"}>Deneme sihirbazı</.link>
            </li>
          </ul>
        </article>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
