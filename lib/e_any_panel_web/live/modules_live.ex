defmodule EAnyPanelWeb.ModulesLive do
  @moduledoc "Ben → Modüller. Advanced capabilities stay off until toggled."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Accounts, Capabilities, EmergencyVault, ErpWebhooks, Nodeingen}
  alias EAnyPanel.ErpWebhooks.Sap

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: "Modüller",
       items: Capabilities.list_for(user.id),
       node: maybe_node(user.id),
       proofs: maybe_proofs(user.id),
       verify_result: nil,
       rules: maybe_rules(user.id),
       peers: Accounts.list_users() |> Enum.reject(&(&1.id == user.id)) |> Enum.take(20),
       rule_form:
         to_form(
           %{"label" => "Acil kasa", "required_approvals" => "2", "inactivity_days" => "30"},
           as: :rule
         ),
       sap_curl: Sap.curl_example(EAnyPanelWeb.Endpoint.url()),
       sap_abap: Sap.abap_example(),
       sap_preset_id: nil
     )}
  end

  def handle_event("toggle", %{"kind" => kind}, socket) do
    user_id = socket.assigns.current_user.id
    current = Enum.find(socket.assigns.items, &(&1.id == kind))
    next_on? = !(current && current.enabled?)

    result =
      if next_on?,
        do: Capabilities.enable(user_id, kind),
        else: Capabilities.disable(user_id, kind)

    case result do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(
           items: Capabilities.list_for(user_id),
           node: maybe_node(user_id),
           proofs: maybe_proofs(user_id),
           rules: maybe_rules(user_id)
         )}

      _ ->
        {:noreply, put_flash(socket, :error, "Modül güncellenemedi")}
    end
  end

  def handle_event("set_adapter", %{"adapter" => adapter}, socket) do
    user_id = socket.assigns.current_user.id

    if Capabilities.enabled?(user_id, "nodeingen_proofs") do
      case Nodeingen.set_anchor_adapter(adapter) do
        {:ok, _} -> {:noreply, assign(socket, node: Nodeingen.public_identity())}
        _ -> {:noreply, put_flash(socket, :error, "Çapa seçilemedi")}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("verify_proof", %{"proof" => params}, socket) do
    result =
      Nodeingen.verify(params["payload_hash"], params["signature"], params["public_key"])

    {:noreply, assign(socket, verify_result: result)}
  end

  def handle_event("checkin", %{"id" => id}, socket) do
    user_id = socket.assigns.current_user.id

    case EmergencyVault.checkin(user_id, id) do
      {:ok, _} -> {:noreply, assign(socket, rules: EmergencyVault.list_rules(user_id))}
      _ -> {:noreply, put_flash(socket, :error, "Check-in yapılamadı")}
    end
  end

  def handle_event("sap_f110_preset", _, socket) do
    user_id = socket.assigns.current_user.id

    attrs =
      Sap.f110_preset()
      |> Map.put("idempotency_key", "f110-test-#{System.unique_integer([:positive])}")

    case ErpWebhooks.create(user_id, attrs) do
      {:ok, env, _} ->
        {:noreply,
         socket
         |> assign(sap_preset_id: env.vault_request_id)
         |> put_flash(:info, "SAP F110 test onay kartı oluşturuldu")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "F110 preset oluşturulamadı: #{inspect(reason)}")}
    end
  end

  def handle_event("create_rule", %{"rule" => params}, socket) do
    user_id = socket.assigns.current_user.id
    trustee_ids = List.wrap(params["trustee_ids"])

    case EmergencyVault.create_rule(user_id, Map.put(params, "approver_ids", trustee_ids)) do
      {:ok, _} ->
        {:noreply, assign(socket, rules: EmergencyVault.list_rules(user_id))}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Kural kaydedilemedi: #{inspect(reason)}")}
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="modules"
      title="Modüller"
      show_fab={false}
    >
      <section id="modules-home" class="grid min-w-0 max-w-full gap-4 overflow-x-hidden">
        <div>
          <p class="text-sm font-semibold text-primary">Modüller</p>
          <h1 class="text-2xl font-bold">Yalnızca açtıkların görünür</h1>
          <p class="mt-1 text-sm opacity-70">
            Temel not uygulaması aynı kalır. Gelişmiş özellikler isteğe bağlıdır.
            Açtığın modül ana menüde tek dokunuşla görünür; kapatınca kalkar.
          </p>
          <.link
            navigate={~p"/admin/notingen/sunucu-ayrimi"}
            id="modules-node-isolation-link"
            class="mt-3 inline-flex min-h-11 items-center text-sm link"
          >
            Sunucu ve modül ayrımı
          </.link>
        </div>

        <div id="modules-list" class="grid gap-3">
          <article
            :for={item <- @items}
            id={"module-#{item.id}"}
            class="min-w-0 rounded-2xl border border-base-300 bg-base-100 p-4"
          >
            <div class="flex min-w-0 items-start justify-between gap-3">
              <div class="min-w-0">
                <h2 class="font-semibold">{item.label}</h2>
                <p class="mt-1 text-sm opacity-70">{item.blurb}</p>
              </div>
              <button
                id={"module-toggle-#{item.id}"}
                type="button"
                class={[
                  "btn btn-sm min-h-11",
                  if(item.enabled?, do: "btn-primary", else: "btn-outline")
                ]}
                phx-click="toggle"
                phx-value-kind={item.id}
              >
                {if item.enabled?, do: "Açık", else: "Kapalı"}
              </button>
            </div>
          </article>
        </div>

        <section
          :if={enabled?(@items, "akis")}
          id="akis-module-panel"
          class="rounded-2xl border border-base-300 p-4"
        >
          <h2 class="font-semibold">Akış</h2>
          <p class="mt-1 text-sm opacity-70">
            Kişisel RSS ve link pinleri. Ortak Akış yalnızca sizin yayınladığınız not kartlarını gösterir.
          </p>
          <.link
            id="akis-module-open"
            navigate={~p"/admin/notingen/akis"}
            class="btn btn-primary btn-sm mt-3 min-h-11"
          >
            Akış'ı aç
          </.link>
        </section>

        <section
          :if={enabled?(@items, "skill_path")}
          id="skill-path-panel"
          class="rounded-2xl border border-base-300 p-4"
        >
          <h2 class="font-semibold">Gelişim Yolu</h2>
          <p class="mt-1 text-sm opacity-70">
            Futbol ve Fitness. Satranç sonra. Not almak kadar sade: yol, 1 satır not, foto, kısa video.
          </p>
          <.link
            id="skill-path-open"
            navigate={~p"/admin/notingen/gelisim"}
            class="btn btn-primary btn-sm mt-3 min-h-11"
          >
            Yolu aç
          </.link>
        </section>

        <section
          :if={enabled?(@items, "erp_webhooks")}
          id="erp-webhooks-panel"
          class="rounded-2xl border border-base-300 p-4"
        >
          <h2 class="font-semibold">SAP onay kapısı</h2>
          <p class="mt-1 text-sm opacity-70">
            Öncelik SAP. Aynı `POST /api/approvals` sözleşmesi CRM ve banka için de geçerlidir.
            Temel not ekranında görünmez.
          </p>
          <button
            id="sap-f110-preset"
            type="button"
            class="btn btn-primary btn-sm mt-3 min-h-11"
            phx-click="sap_f110_preset"
          >
            F110 test preset oluştur
          </button>
          <p :if={@sap_preset_id} id="sap-f110-created" class="mt-2 text-xs">
            Kart #{@sap_preset_id} hazır.
            <.link navigate={~p"/admin/approvals"} class="link">Onaylar</.link>
          </p>
          <div class="mt-4 grid gap-3">
            <div>
              <p class="text-xs font-semibold">cURL</p>
              <pre
                id="sap-curl-example"
                class="mt-1 max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 text-xs"
                phx-no-curly-interpolation
              ><%= @sap_curl %></pre>
            </div>
            <div>
              <p class="text-xs font-semibold">ABAP CL_HTTP_CLIENT</p>
              <pre
                id="sap-abap-example"
                class="mt-1 max-w-full overflow-x-auto whitespace-pre-wrap break-all rounded-xl bg-base-200 p-3 text-xs"
                phx-no-curly-interpolation
              ><%= @sap_abap %></pre>
            </div>
          </div>
        </section>

        <section
          :if={enabled?(@items, "emergency_vault")}
          id="emergency-vault-panel"
          class="rounded-2xl border border-base-300 p-4"
        >
          <h2 class="font-semibold">Acil kasa kuralı</h2>
          <p class="mt-1 text-sm opacity-70">Sırlar bu ekranda ve yanıtlarda yer almaz.</p>
          <.form
            for={@rule_form}
            id="emergency-rule-form"
            phx-submit="create_rule"
            class="mt-3 grid gap-2"
          >
            <.input field={@rule_form[:label]} label="Etiket" />
            <.input field={@rule_form[:required_approvals]} type="number" label="Gerekli onay (N)" />
            <.input field={@rule_form[:inactivity_days]} type="number" label="Hareketsizlik (gün)" />
            <label class="text-sm">Vasiler</label>
            <select
              id="emergency-trustees"
              name="rule[trustee_ids][]"
              multiple
              class="select select-bordered min-h-24"
            >
              <option :for={peer <- @peers} value={peer.id}>{peer.email}</option>
            </select>
            <button id="emergency-rule-save" type="submit" class="btn btn-primary min-h-11">
              Kuralı kaydet
            </button>
          </.form>
          <ul id="emergency-rule-list" class="mt-3 grid gap-2">
            <li
              :for={rule <- @rules}
              id={"emergency-rule-#{rule.id}"}
              class="rounded-xl border border-base-300 p-3"
            >
              <p class="font-medium">{rule.label} · {rule.status}</p>
              <p class="text-xs opacity-70">
                {rule.required_approvals} / {length(rule.trustees)} vasi
              </p>
              <button
                id={"emergency-checkin-#{rule.id}"}
                type="button"
                class="btn btn-outline btn-sm mt-2"
                phx-click="checkin"
                phx-value-id={rule.id}
              >
                Buradayım
              </button>
            </li>
          </ul>
        </section>

        <section
          :if={enabled?(@items, "nodeingen_proofs")}
          id="nodeingen-panel"
          class="min-w-0 rounded-2xl border border-base-300 p-4"
        >
          <h2 class="font-semibold">NODEINGEN node</h2>
          <p id="nodeingen-did" class="mt-2 break-all font-mono text-xs">{@node && @node.did}</p>
          <p id="nodeingen-pubkey" class="mt-1 break-all font-mono text-xs">
            {@node && @node.public_key}
          </p>
          <form id="anchor-adapter-form" phx-change="set_adapter" class="mt-3">
            <label class="text-sm" for="anchor-adapter">Çapa adaptörü</label>
            <select id="anchor-adapter" name="adapter" class="select select-bordered mt-1 w-full">
              <option value="none" selected={@node && @node.anchor_adapter == "none"}>
                none (yerel, ücretsiz)
              </option>
              <option
                value="opentimestamps"
                selected={@node && @node.anchor_adapter == "opentimestamps"}
              >
                opentimestamps
              </option>
              <option value="base" selected={@node && @node.anchor_adapter == "base"}>base</option>
              <option
                value="avalanche_c_chain"
                selected={@node && @node.anchor_adapter == "avalanche_c_chain"}
              >
                avalanche_c_chain
              </option>
            </select>
          </form>
          <p class="mt-2 text-xs opacity-60">
            Gelecek kanca: Rust iroh P2P şifreli eşitleme ve Shamir anahtar payları. Not ve sırlar çapaya gitmez.
          </p>
          <.form
            for={to_form(%{}, as: :proof)}
            id="proof-verify-form"
            phx-submit="verify_proof"
            class="mt-4 grid gap-2"
          >
            <.input name="proof[payload_hash]" value="" label="payload hash" />
            <.input name="proof[signature]" value="" label="signature" />
            <.input name="proof[public_key]" value="" label="public key" />
            <button id="proof-verify-btn" type="submit" class="btn btn-outline min-h-11">
              Doğrula
            </button>
          </.form>
          <p :if={@verify_result == {:ok, :valid}} id="proof-verify-ok" class="text-success">
            Geçerli kanıt
          </p>
          <p :if={match?({:error, _}, @verify_result)} id="proof-verify-bad" class="text-error">
            Geçersiz kanıt
          </p>
          <ul id="proof-recent" class="mt-3 grid gap-1 text-xs font-mono">
            <li :for={proof <- @proofs} id={"proof-#{proof.id}"}>{proof.payload_hash}</li>
          </ul>
        </section>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp enabled?(items, id), do: Enum.any?(items, &(&1.id == id and &1.enabled?))

  defp maybe_node(user_id) do
    if Capabilities.enabled?(user_id, "nodeingen_proofs"),
      do: Nodeingen.public_identity(),
      else: nil
  end

  defp maybe_proofs(user_id) do
    if Capabilities.enabled?(user_id, "nodeingen_proofs"),
      do: Nodeingen.list_recent_proofs(8),
      else: []
  end

  defp maybe_rules(user_id) do
    if Capabilities.enabled?(user_id, "emergency_vault"),
      do: EmergencyVault.list_rules(user_id),
      else: []
  end
end
