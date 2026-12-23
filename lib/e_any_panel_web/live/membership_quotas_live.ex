defmodule EAnyPanelWeb.MembershipQuotasLive do
  @moduledoc "Ben → Üyelik kotaları. Remaining membership usage, reset time, manual update."

  use EAnyPanelWeb, :live_view

  alias EAnyPanel.LocalTime
  alias EAnyPanel.MembershipQuotas

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: "Üyelik kotaları",
       editing: nil
     )
     |> load_quotas()}
  end

  def handle_event("refresh", _params, socket) do
    {:ok, _} = MembershipQuotas.refresh(socket.assigns.current_user.id)

    {:noreply,
     socket
     |> put_flash(:info, "Otomatik kaynaklar denendi. Desteklenmeyen kota uydurulmadı.")
     |> load_quotas()}
  end

  def handle_event("edit", %{"provider" => provider, "window" => window_key}, socket) do
    {:noreply, assign(socket, editing: {provider, window_key}) |> load_quotas()}
  end

  def handle_event("cancel_edit", _params, socket) do
    {:noreply, assign(socket, editing: nil)}
  end

  def handle_event("save", %{"quota" => params}, socket) do
    user_id = socket.assigns.current_user.id
    provider = params["provider"]
    window_key = params["window_key"]

    case MembershipQuotas.save_manual(user_id, provider, window_key, params) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(editing: nil)
         |> put_flash(:info, "Kota kaydedildi")
         |> load_quotas()}

      {:error, :empty} ->
        {:noreply, put_flash(socket, :error, "Kalan kota veya sıfırlanma zamanı girin")}

      {:error, :invalid_percent} ->
        {:noreply, put_flash(socket, :error, "Kalan oran 0 ile 100 arasında olmalı")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kota kaydedilemedi")}
    end
  end

  defp load_quotas(socket) do
    user_id = socket.assigns.current_user.id
    providers = MembershipQuotas.list_for(user_id)
    alerts = MembershipQuotas.approaching(user_id)

    socket
    |> assign(providers: providers, alerts: alerts)
    |> assign(forms: forms_for(providers))
  end

  defp forms_for(providers) do
    providers
    |> Enum.flat_map(& &1.windows)
    |> Map.new(fn window ->
      key = {window.provider, window.window_key}

      form =
        to_form(
          %{
            "provider" => window.provider,
            "window_key" => window.window_key,
            "remaining_percent" => percent_input(window.remaining_percent),
            "remaining_amount" => window.remaining_amount || "",
            "remaining_unit" => window.remaining_unit || "percent",
            "resets_at" => reset_input(window),
            "timezone" => window.timezone || "Europe/Istanbul",
            "notes" => window.notes || ""
          },
          as: :quota
        )

      {key, form}
    end)
  end

  defp percent_input(nil), do: ""
  defp percent_input(percent) when is_number(percent), do: to_string(percent)

  defp reset_input(%{resets_at: nil}), do: ""

  defp reset_input(%{resets_at: datetime, timezone: "UTC"}) do
    Calendar.strftime(datetime, "%Y-%m-%dT%H:%M")
  end

  defp reset_input(%{resets_at: datetime}) do
    LocalTime.to_istanbul_input(datetime)
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="quotas"
      title="Üyelik kotaları"
      show_fab={false}
    >
      <section id="quota-home" class="grid min-w-0 gap-4">
        <div>
          <p class="text-sm font-semibold text-primary">Üyelik</p>
          <h1 class="text-2xl font-bold">Kalan kota ve sıfırlanma</h1>
          <p class="mt-1 text-sm opacity-70">
            Cursor, ChatGPT ve Google Antigravity üyelik kotası. Geliştirici API faturası ayrıdır.
            Desteklenmeyen değer yazılmaz.
          </p>
        </div>

        <div
          :if={@alerts != []}
          id="quota-alert"
          class="rounded-2xl border border-warning/40 bg-warning/10 px-4 py-3"
        >
          <p class="text-sm font-semibold">Sıfırlanma yaklaşıyor</p>
          <ul class="mt-2 grid gap-1 text-sm">
            <li :for={alert <- @alerts} id={"quota-alert-#{alert.provider}-#{alert.window_key}"}>
              {alert.provider_label} · {alert.label}: {alert.remaining_label}
              <%= if alert.reset_label do %>
                · {alert.reset_label}
              <% end %>
            </li>
          </ul>
        </div>

        <button
          id="quota-refresh"
          type="button"
          class="btn btn-primary min-h-11"
          phx-click="refresh"
        >
          Otomatik kaynakları dene
        </button>

        <article
          :for={provider <- @providers}
          id={"quota-provider-#{provider.id}"}
          class="ntg-composer grid gap-3"
        >
          <div class="flex items-start justify-between gap-3">
            <div>
              <h2 class="text-lg font-semibold">{provider.label}</h2>
              <p class="text-xs opacity-70">{provider.official_check}</p>
            </div>
            <span
              id={"quota-auto-#{provider.id}"}
              class={[
                "badge badge-sm",
                provider.auto_status == "ok" && "badge-success",
                provider.auto_status in ["unsupported", "unavailable"] && "badge-ghost",
                provider.auto_status == "error" && "badge-error",
                provider.auto_status == "unchecked" && "badge-outline"
              ]}
            >
              {auto_status_label(provider.auto_status)}
            </span>
          </div>

          <p id={"quota-auto-detail-#{provider.id}"} class="text-sm opacity-80">
            {provider.auto_detail}
          </p>
          <p class="text-xs opacity-60">
            Son otomatik deneme: {MembershipQuotas.format_updated(provider.last_checked_at)}
          </p>

          <div
            :for={window <- provider.windows}
            id={"quota-window-#{provider.id}-#{window.window_key}"}
            class={[
              "rounded-xl border px-3 py-3",
              window.alert? && "border-warning",
              !window.alert? && "border-base-300"
            ]}
          >
            <div class="flex items-start justify-between gap-2">
              <div>
                <p class="text-sm font-semibold">{window.label}</p>
                <p
                  id={"quota-remaining-#{provider.id}-#{window.window_key}"}
                  class="text-base font-bold"
                >
                  {window.remaining_label}
                </p>
              </div>
              <span
                id={"quota-status-#{provider.id}-#{window.window_key}"}
                class="badge badge-outline badge-sm"
              >
                {window.status_label}
              </span>
            </div>

            <dl class="mt-2 grid gap-1 text-xs opacity-80">
              <div>
                Sıfırlanma:
                <span id={"quota-reset-#{provider.id}-#{window.window_key}"}>
                  {window.reset_label || "Girilmedi"}
                </span>
              </div>
              <div>
                Saat dilimi:
                <span id={"quota-tz-#{provider.id}-#{window.window_key}"}>{window.timezone}</span>
              </div>
              <div>
                Son güncelleme:
                <span id={"quota-updated-#{provider.id}-#{window.window_key}"}>
                  {window.updated_label}
                </span>
              </div>
              <div>
                Kaynak:
                <span id={"quota-source-#{provider.id}-#{window.window_key}"}>
                  {window.source_label}
                </span>
              </div>
            </dl>

            <p :if={window.notes != ""} class="mt-2 text-xs opacity-70">{window.notes}</p>

            <button
              id={"quota-edit-#{provider.id}-#{window.window_key}"}
              type="button"
              class="btn btn-ghost btn-sm mt-2 min-h-11"
              phx-click="edit"
              phx-value-provider={provider.id}
              phx-value-window={window.window_key}
            >
              Elle güncelle
            </button>

            <%= if @editing == {provider.id, window.window_key} do %>
              <% form = Map.fetch!(@forms, {provider.id, window.window_key}) %>
              <.form
                for={form}
                id={"quota-form-#{provider.id}-#{window.window_key}"}
                phx-submit="save"
                class="mt-3 grid gap-2"
              >
                <input type="hidden" name="quota[provider]" value={provider.id} />
                <input type="hidden" name="quota[window_key]" value={window.window_key} />
                <.input
                  field={form[:remaining_percent]}
                  type="number"
                  label="Kalan oran (%)"
                  min="0"
                  max="100"
                  step="0.01"
                />
                <.input
                  field={form[:remaining_amount]}
                  type="text"
                  label="Kalan miktar (isteğe bağlı)"
                />
                <.input
                  field={form[:remaining_unit]}
                  type="select"
                  label="Miktar birimi"
                  options={[
                    {"Oran", "percent"},
                    {"Adet", "count"},
                    {"Token", "tokens"},
                    {"USD", "usd"},
                    {"Diğer", "other"}
                  ]}
                />
                <.input field={form[:resets_at]} type="datetime-local" label="Sıfırlanma zamanı" />
                <.input
                  field={form[:timezone]}
                  type="select"
                  label="Saat dilimi"
                  options={[{"Europe/Istanbul", "Europe/Istanbul"}, {"UTC", "UTC"}]}
                />
                <.input field={form[:notes]} type="text" label="Not" />
                <div class="flex gap-2">
                  <button
                    id={"quota-save-#{provider.id}-#{window.window_key}"}
                    type="submit"
                    class="btn btn-primary min-h-11"
                  >
                    Kaydet
                  </button>
                  <button
                    id={"quota-cancel-#{provider.id}-#{window.window_key}"}
                    type="button"
                    class="btn btn-ghost min-h-11"
                    phx-click="cancel_edit"
                  >
                    Vazgeç
                  </button>
                </div>
              </.form>
            <% end %>
          </div>
        </article>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp auto_status_label("ok"), do: "Otomatik"
  defp auto_status_label("unsupported"), do: "Otomatik yok"
  defp auto_status_label("unavailable"), do: "Kaynak yok"
  defp auto_status_label("error"), do: "Hata"
  defp auto_status_label(_), do: "Denenmedi"
end
