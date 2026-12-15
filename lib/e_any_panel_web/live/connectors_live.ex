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
       page_title: "Bağla · NOTINGEN",
       items: Connectors.list_for(user.id),
       mcp_url: mcp_url()
     )}
  end

  defp mcp_url do
    base =
      Application.get_env(:e_any_panel, EAnyPanelWeb.Endpoint)
      |> Keyword.get(:url, [])
      |> then(fn url ->
        host = Keyword.get(url, :host, "panel.e-any.online")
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
      {:noreply, put_flash(socket, :info, "Çekirdek bağlantı her zaman açık")}
    else
      current = Enum.find(socket.assigns.items, &(&1.kind == kind))
      next = if current && current.status in ~w(on linked), do: "off", else: "on"

      case Connectors.set_status(user_id, kind, next) do
        {:ok, _} ->
          {:noreply, assign(socket, items: Connectors.list_for(user_id))}

        {:ok, :core_always_on} ->
          {:noreply, put_flash(socket, :info, "Çekirdek bağlantı her zaman açık")}

        _ ->
          {:noreply, put_flash(socket, :error, "Güncellenemedi")}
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
      unread={0}
      show_fab={false}
    >
      <section id="connectors-page" class="grid gap-4">
        <div>
          <p class="text-sm font-semibold text-primary">Bağla</p>
          <h1 class="text-2xl font-bold">Ne açık olsun?</h1>
          <p class="mt-1 text-sm opacity-70">
            Varsayılan: Notlar, Mesajlaşma, Şifre kasası, Onay (mesaj içinde). Diğerleri sonra.
          </p>
        </div>

        <section id="chatgpt-mcp-connect" class="ntg-composer grid gap-3">
          <div>
            <p class="ntg-kicker">ChatGPT</p>
            <h2 class="text-lg font-semibold">MCP olarak ekle</h2>
            <p class="mt-1 text-sm opacity-70">
              ChatGPT masaüstü → Ayarlar → Eklentiler → MCP’ler → Ekle → Streamable HTTP.
              Dizindeki Gmail gibi uygulama değil; senin özel MCP sunucun.
            </p>
          </div>

          <div>
            <p class="text-xs font-semibold opacity-60">1. URL</p>
            <input
              id="mcp-server-url"
              class="input input-bordered mt-1 w-full font-mono text-xs"
              readonly
              value={@mcp_url}
            />
          </div>

          <div>
            <p class="text-xs font-semibold opacity-60">2. Bearer token</p>
            <p class="mt-1 text-sm opacity-80">
              <.link class="link" navigate={~p"/admin/api-tokens"}>API belirteçleri</.link>
              sayfasında ad: <code>chatgpt</code>, kapsam: <code>vault,cards,write</code>.
              Çıkan <code>eany_…</code>
              değerini bir kez kopyala.
            </p>
          </div>

          <ol class="list-decimal space-y-1 pl-5 text-sm opacity-80">
            <li>ChatGPT masaüstü → Eklentiler → <strong>MCP’ler</strong> → <strong>Ekle</strong></li>
            <li>Tür: <strong>Streamable HTTP</strong></li>
            <li>URL: yukarıdaki adres</li>
            <li>Kimlik doğrulama: Bearer / Authorization header → <code>Bearer eany_…</code></li>
            <li>Kaydet → Restart → sohbette <code>/mcp</code> ile kontrol</li>
            <li>Test: “NOTINGEN’de ‘ChatGPT deneme’ notu kaydet”</li>
          </ol>

          <p class="text-xs opacity-60">
            Şifre araçları yalnızca onay ister; modele düz şifre dönmez. Canlı panel açık olmalı.
          </p>
        </section>

        <div id="connectors-core" class="grid gap-2">
          <p class="text-xs font-semibold uppercase tracking-wide opacity-60">Çekirdek</p>
          <article
            :for={item <- Enum.filter(@items, & &1.core?)}
            id={"connector-" <> item.kind}
            class="rounded-xl border border-base-300 bg-base-100 p-4"
          >
            <div class="flex items-start justify-between gap-3">
              <div>
                <p class="font-semibold">{item.label}</p>
                <p class="mt-1 text-sm opacity-70">{item.blurb}</p>
              </div>
              <span class="badge badge-primary">Açık</span>
            </div>
          </article>
        </div>

        <div id="connectors-optional" class="grid gap-2">
          <p class="text-xs font-semibold uppercase tracking-wide opacity-60">Sonra genişlet</p>
          <article
            :for={item <- Enum.reject(@items, & &1.core?)}
            id={"connector-" <> item.kind}
            class="rounded-xl border border-base-300 bg-base-100 p-4"
          >
            <div class="flex items-start justify-between gap-3">
              <div>
                <p class="font-semibold">{item.label}</p>
                <p class="mt-1 text-sm opacity-70">{item.blurb}</p>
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
                {if item.status in ~w(on linked), do: "Açık", else: "Bağla"}
              </button>
            </div>
          </article>
        </div>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
