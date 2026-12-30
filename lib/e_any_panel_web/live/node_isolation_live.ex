defmodule EAnyPanelWeb.NodeIsolationLive do
  @moduledoc "Ben → Modüller → Sunucu ve modül ayrımı. Notes home stays untouched."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Node
  alias EAnyPanel.Node.Probe

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if EAnyPanel.Accounts.admin?(user) do
      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "Sunucu ve modül ayrımı",
         node_info: Node.info(),
         snippet_full: Node.compose_snippet("full"),
         snippet_onay: Node.compose_snippet("onay"),
         env_full: Node.env_snippet("full"),
         env_onay: Node.env_snippet("onay"),
         probe_message: nil
       )
       |> load_routes()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Yönetim için yönetici girişi gerekir.")
       |> redirect(to: "/admin/notingen")}
    end
  end

  def handle_event("save_route", %{"route" => params}, socket) do
    user_id = socket.assigns.current_user.id
    module_id = params["module_id"]

    case Node.put_route(user_id, module_id, params) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Modül yerleşimi kaydedildi")
         |> load_routes()}

      {:error, :blank_url} ->
        {:noreply, put_flash(socket, :error, "Ayrık düğüm için adres gerekli")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Yerleşim kaydedilemedi")}
    end
  end

  def handle_event("probe", %{"module_id" => module_id}, socket) do
    user_id = socket.assigns.current_user.id
    route = Enum.find(socket.assigns.routes, &(&1.id == module_id))
    url = route && route.remote_base_url

    result =
      if is_binary(url) and url != "" do
        Probe.check(url)
      else
        {:error, :blank_url}
      end

    _ = Node.record_probe(user_id, module_id, result)

    message =
      case result do
        {:ok, info} ->
          "Bağlandı: #{info.node_name}"

        {:error, :blank_url} ->
          "Önce ayrık düğüm adresini kaydedin"

        {:error, _} ->
          "Düğüm yanıt vermedi"
      end

    {:noreply,
     socket
     |> assign(probe_message: message)
     |> load_routes()}
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="modules"
      title="Sunucu ayrımı"
      show_fab={false}
    >
      <section id="node-isolation-home" class="grid min-w-0 max-w-full gap-4 overflow-x-hidden">
        <div>
          <p class="text-sm font-semibold text-primary">Sunucu ve modül ayrımı</p>
          <h1 class="text-2xl font-bold">Bu düğüm nerede çalışıyor</h1>
          <p class="mt-1 text-sm opacity-70">
            Notlar sade kalır. Tam kurulum veya yalnızca seçili modül kendi sunucunda durabilir.
          </p>
          <.link
            navigate={~p"/admin/notingen/moduller"}
            id="node-isolation-back"
            class="mt-2 inline-flex min-h-11 items-center text-sm link"
          >
            Modüllere dön
          </.link>
        </div>

        <article
          id="node-status-card"
          class="min-w-0 rounded-2xl border border-base-300 bg-base-100 p-4"
        >
          <p class="text-xs uppercase tracking-wide opacity-60">Bu düğüm</p>
          <h2 id="node-name" class="mt-1 break-all text-lg font-semibold">{@node_info.node_name}</h2>
          <p id="node-mode" class="mt-1 text-sm">{@node_info.mode_label}</p>
          <p id="node-deployment-mode" class="text-xs opacity-60">{@node_info.deployment_mode}</p>
          <ul id="node-enabled-modules" class="mt-3 flex flex-wrap gap-2">
            <li
              :for={mod_id <- @node_info.enabled_modules}
              id={"node-enabled-#{mod_id}"}
              class="rounded-full border border-base-300 px-3 py-1 text-xs"
            >
              {mod_id}
            </li>
          </ul>
        </article>

        <section id="node-route-list" class="grid gap-3">
          <article
            :for={route <- @routes}
            id={"node-route-#{route.id}"}
            class="min-w-0 rounded-2xl border border-base-300 bg-base-100 p-4"
          >
            <h2 class="font-semibold">{route.label}</h2>
            <p class="mt-1 text-sm opacity-70">{route.blurb}</p>
            <p class="mt-1 text-xs opacity-60">
              {if route.local_enabled?, do: "Bu düğümde açık", else: "Bu düğümde kapalı"}
            </p>

            <.form
              for={
                to_form(
                  %{
                    "module_id" => route.id,
                    "placement" => route.placement,
                    "remote_base_url" => route.remote_base_url
                  },
                  as: :route,
                  id: "node-route-form-#{route.id}"
                )
              }
              id={"node-route-form-#{route.id}"}
              phx-submit="save_route"
              class="mt-3 grid gap-2"
            >
              <input type="hidden" name="route[module_id]" value={route.id} />
              <label class="text-sm" for={"node-placement-#{route.id}"}>Yerleşim</label>
              <select
                id={"node-placement-#{route.id}"}
                name="route[placement]"
                class="select select-bordered min-h-11 w-full"
              >
                <option value="local" selected={route.placement == "local"}>Bu Sunucu (Yerel)</option>
                <option value="remote" selected={route.placement == "remote"}>
                  Kendi Sunucum / Bilgisayarım (Ayrık Düğüm)
                </option>
              </select>
              <.input
                id={"node-remote-url-#{route.id}"}
                name="route[remote_base_url]"
                type="url"
                value={route.remote_base_url}
                label="Ayrık düğüm adresi"
                placeholder="https://onay.sirket.local"
              />
              <button
                id={"node-route-save-#{route.id}"}
                type="submit"
                class="btn btn-primary min-h-11"
              >
                Kaydet
              </button>
            </.form>

            <div class="mt-3 flex flex-wrap gap-2">
              <button
                id={"node-probe-#{route.id}"}
                type="button"
                class="btn btn-outline btn-sm min-h-11"
                phx-click="probe"
                phx-value-module_id={route.id}
              >
                Bağlantıyı dene
              </button>
              <a
                :if={route.placement == "remote" and route.remote_base_url not in [nil, ""]}
                id={"node-open-#{route.id}"}
                href={route.remote_base_url <> route.path}
                class="btn btn-outline btn-sm min-h-11"
                target="_blank"
                rel="noopener noreferrer"
              >
                Ayrık düğümü aç
              </a>
            </div>
            <p
              :if={route.last_probe_detail}
              id={"node-probe-result-#{route.id}"}
              class="mt-2 text-xs"
            >
              {if route.last_probe_ok, do: "Son deneme başarılı", else: "Son deneme başarısız"}
              <%= if route.last_probe_node_name do %>
                · {route.last_probe_node_name}
              <% end %>
            </p>
          </article>
        </section>

        <p :if={@probe_message} id="node-probe-banner" class="text-sm">{@probe_message}</p>

        <section id="node-snippet-full" class="min-w-0 rounded-2xl border border-base-300 p-4">
          <div class="flex items-start justify-between gap-2">
            <h2 class="font-semibold">Tüm NOTINGEN'i kendi sunucuna kur</h2>
            <button
              id="node-copy-full"
              type="button"
              class="btn btn-ghost btn-sm min-h-11"
              phx-hook="CopyButton"
              data-copy={@snippet_full}
              aria-label="Tam kurulum komutunu kopyala"
            >
              Kopyala
            </button>
          </div>
          <pre
            id="node-snippet-full-text"
            class="mt-2 max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 text-xs"
            phx-no-curly-interpolation
          ><%= @snippet_full %></pre>
          <pre
            id="node-env-full-text"
            class="mt-2 max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 text-xs"
            phx-no-curly-interpolation
          ><%= @env_full %></pre>
        </section>

        <section id="node-snippet-onay" class="min-w-0 rounded-2xl border border-base-300 p-4">
          <div class="flex items-start justify-between gap-2">
            <h2 class="font-semibold">Sadece seçili modülü ayır (Şirket Onay)</h2>
            <button
              id="node-copy-onay"
              type="button"
              class="btn btn-ghost btn-sm min-h-11"
              phx-hook="CopyButton"
              data-copy={@snippet_onay}
              aria-label="Onay düğümü komutunu kopyala"
            >
              Kopyala
            </button>
          </div>
          <pre
            id="node-snippet-onay-text"
            class="mt-2 max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 text-xs"
            phx-no-curly-interpolation
          ><%= @snippet_onay %></pre>
          <pre
            id="node-env-onay-text"
            class="mt-2 max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 text-xs"
            phx-no-curly-interpolation
          ><%= @env_onay %></pre>
        </section>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp load_routes(socket) do
    assign(socket, routes: Node.list_routes(socket.assigns.current_user.id))
  end
end
