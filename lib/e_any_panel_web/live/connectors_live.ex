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
       items: Connectors.list_for(user.id)
     )}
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
