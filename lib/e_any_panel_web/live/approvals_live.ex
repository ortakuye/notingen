defmodule EAnyPanelWeb.ApprovalsLive do
  @moduledoc "NOTINGEN Onaylar — vault / secret request approval inbox."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Audit, VaultRequests}
  alias EAnyPanel.VaultRequests.ApprovalPin

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, "notingen:approvals:#{user.id}")
    end

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: "Onaylar · NOTINGEN",
       pending: VaultRequests.list_pending(user.id),
       recent: VaultRequests.list_recent(user.id, 30),
       audit: Audit.vault_recent(user.id, 25),
       pin_configured?: ApprovalPin.configured?(user.id),
       selected: nil,
       pin: "",
       flash_local: nil
     )}
  end

  def handle_info({:vault_request_pending, _pub}, socket) do
    {:noreply, refresh(socket) |> put_flash(:info, "Yeni NOTINGEN onay isteği")}
  end

  def handle_info({:vault_request_resolved, _pub}, socket) do
    {:noreply, refresh(socket)}
  end

  def handle_event("select", %{"id" => id}, socket) do
    case VaultRequests.get(socket.assigns.current_user.id, id) do
      {:ok, req} -> {:noreply, assign(socket, selected: VaultRequests.public(req), pin: "")}
      _ -> {:noreply, put_flash(socket, :error, "İstek bulunamadı")}
    end
  end

  def handle_event("clear", _, socket), do: {:noreply, assign(socket, selected: nil, pin: "")}

  def handle_event("pin_change", params, socket) do
    pin = params["pin"] || get_in(params, ["approval_pin"]) || ""
    {:noreply, assign(socket, pin: pin)}
  end

  def handle_event("approve_once", _, socket), do: do_approve(socket, :once)

  def handle_event("approve_minutes", %{"minutes" => minutes}, socket) do
    {n, _} = Integer.parse(to_string(minutes))
    do_approve(socket, {:minutes, n})
  end

  def handle_event("deny", _, socket) do
    sel = socket.assigns.selected

    case VaultRequests.deny(socket.assigns.current_user.id, sel.id, socket.assigns.pin, %{
           "actor" => "notingen-approvals"
         }) do
      {:ok, _} ->
        {:noreply,
         socket
         |> refresh()
         |> assign(selected: nil, pin: "")
         |> put_flash(:info, "İstek reddedildi")}

      {:error, :pin_invalid} ->
        {:noreply, put_flash(socket, :error, "PIN hatalı")}

      {:error, :pin_required} ->
        {:noreply, put_flash(socket, :error, "Onay için PIN girin (ilk seferde kaydedilir)")}

      {:error, :already_decided} ->
        {:noreply, put_flash(socket, :error, "Bu isteğe zaten karar verdiniz")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Reddedilemedi")}
    end
  end

  def handle_event("revoke", %{"id" => id}, socket) do
    case VaultRequests.revoke(socket.assigns.current_user.id, id, %{
           "actor" => "notingen-approvals"
         }) do
      {:ok, _} -> {:noreply, refresh(socket) |> put_flash(:info, "İzin iptal edildi")}
      _ -> {:noreply, put_flash(socket, :error, "İptal edilemedi")}
    end
  end

  defp do_approve(socket, mode) do
    sel = socket.assigns.selected

    case VaultRequests.approve(
           socket.assigns.current_user.id,
           sel.id,
           socket.assigns.pin,
           mode,
           %{
             "actor" => "notingen-approvals",
             "device_confirmed" => true
           }
         ) do
      {:ok, result} ->
        pending_partial? = result.status == "pending"

        note =
          cond do
            pending_partial? ->
              "Onay kaydedildi · #{result.approved_count} / #{result.required_approvals}"

            true ->
              case result[:delivery] || result["delivery"] do
                "brokered" -> "Onaylandı · brokered grant verildi (şifre AI'ya gitmedi)"
                "sealed" -> "Onaylandı · mühürlü teslim (model metnine koyma)"
                "plain" -> "Onaylandı · gizli olmayan öğe"
                _ -> "Onaylandı"
              end
          end

        selected = if pending_partial?, do: result, else: nil

        {:noreply,
         socket
         |> refresh()
         |> assign(selected: selected, pin: "", pin_configured?: true)
         |> put_flash(:info, note)}

      {:error, :pin_invalid} ->
        {:noreply, put_flash(socket, :error, "PIN hatalı")}

      {:error, :pin_required} ->
        {:noreply, put_flash(socket, :error, "Onay için PIN girin (ilk seferde kaydedilir)")}

      {:error, :item_not_found} ->
        {:noreply, put_flash(socket, :error, "Kasadaki öğe bulunamadı")}

      {:error, :missing_agent_public_key} ->
        {:noreply, put_flash(socket, :error, "Reveal için ajan public key gerekli (sealed)")}

      {:error, :plain_not_allowed_for_secrets} ->
        {:noreply, put_flash(socket, :error, "Şifreler düz metin olarak verilemez")}

      {:error, :device_only_requires_device_approval} ->
        {:noreply, put_flash(socket, :error, "Cihaz-içi öğe yalnızca bu cihazda onaylanır")}

      {:error, :already_decided} ->
        {:noreply, put_flash(socket, :error, "Bu isteğe zaten karar verdiniz")}

      {:error, {:not_pending, status}} ->
        {:noreply, put_flash(socket, :error, "İstek artık beklemiyor (#{status})")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Onaylanamadı: #{inspect(reason)}")}
    end
  end

  defp viewer_decided?(selected, user_id) do
    Enum.any?(selected[:approvers] || [], fn a ->
      a.user_id == user_id and a.status in ["approved", "denied"]
    end)
  end

  defp refresh(socket) do
    uid = socket.assigns.current_user.id

    assign(socket,
      pending: VaultRequests.list_pending(uid),
      recent: VaultRequests.list_recent(uid, 30),
      audit: Audit.vault_recent(uid, 25),
      pin_configured?: ApprovalPin.configured?(uid)
    )
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="approvals"
      title="Onaylar"
      show_fab={false}
    >
      <section id="approvals-home" class="grid gap-4">
        <p class="text-sm opacity-70">
          Onaylar önce Mesajlar’da kart olarak düşer; burası yedek. Şifre AI yanıtına asla girmez.
          PIN gerekir. N kişi onayında eşik dolunca işlem tamamlanır.
        </p>

        <div
          :if={@selected}
          id="approval-card"
          class="rounded-xl border border-warning/50 bg-warning/10 p-4"
        >
          <div class="flex items-start justify-between gap-2">
            <h2 class="text-lg font-semibold">Onay kartı</h2>
            <button
              type="button"
              id="approval-clear"
              class="btn btn-ghost btn-sm min-h-11"
              phx-click="clear"
            >
              Kapat
            </button>
          </div>
          <dl class="mt-3 grid gap-2 text-sm">
            <div>
              <dt class="opacity-60">Ajan</dt>
              <dd class="font-medium">{@selected.agent_name}</dd>
            </div>
            <div>
              <dt class="opacity-60">Kaynak</dt>
              <dd>{@selected[:source_system] || "manual"} · {@selected[:source_ref] || "—"}</dd>
            </div>
            <div>
              <dt class="opacity-60">Öğe</dt>
              <dd class="font-medium">{@selected.title}</dd>
            </div>
            <div>
              <dt class="opacity-60">Tür</dt>
              <dd>{@selected.item_kind} · {@selected.scope}</dd>
            </div>
            <div>
              <dt class="opacity-60">Onay durumu</dt>
              <dd id="approval-quorum">
                {@selected[:approved_count] || 0} / {@selected[:required_approvals] || 1}
                <span :if={@selected[:conversation_id]} class="opacity-60">
                  · sohbet {@selected.conversation_id}
                </span>
              </dd>
            </div>
            <div>
              <dt class="opacity-60">Kararlar</dt>
              <dd>
                <ul id="approval-approvers" class="grid gap-1">
                  <li :for={a <- @selected[:approvers] || []}>
                    {a.email || "kullanıcı #{a.user_id}"} · {a.status}
                  </li>
                </ul>
              </dd>
            </div>
            <div>
              <dt class="opacity-60">Neden</dt>
              <dd>{@selected.purpose}</dd>
            </div>
            <div :if={is_map(@selected[:sap]) and map_size(@selected[:sap]) > 0} id="approval-sap">
              <dt class="opacity-60">SAP</dt>
              <dd class="grid grid-cols-2 gap-1 text-xs">
                <span :if={@selected.sap["bukrs"]}>Şirket {@selected.sap["bukrs"]}</span>
                <span :if={@selected.sap["belnr"]}>Belge {@selected.sap["belnr"]}</span>
                <span :if={@selected.sap["gjahr"]}>Yıl {@selected.sap["gjahr"]}</span>
                <span :if={@selected.sap["laufd"]}>F110 {@selected.sap["laufd"]}</span>
                <span :if={@selected.sap["laufi"]}>Koşu {@selected.sap["laufi"]}</span>
                <span :if={@selected.sap["tcode"]}>{@selected.sap["tcode"]}</span>
                <span :if={@selected.sap["vendor_code"]}>Satıcı {@selected.sap["vendor_code"]}</span>
                <span :if={@selected.sap["iban"]} class="col-span-2 break-all">
                  IBAN {@selected.sap["iban"]}
                </span>
                <span :if={@selected[:amount]}>
                  {@selected.amount} {@selected[:currency]}
                </span>
              </dd>
            </div>
            <div>
              <dt class="opacity-60">Hedef</dt>
              <dd class="break-all">{@selected.target}</dd>
            </div>
            <div>
              <dt class="opacity-60">TTL</dt>
              <dd>{@selected.ttl_seconds} sn · {@selected.delivery_mode}</dd>
            </div>
            <div :if={@selected.flagged_external} class="text-error">
              ⚠ Harici içerikten gelmiş olabilir — dikkatli onaylayın ({@selected.flag_reason})
            </div>
            <div :if={@selected.device_only} class="text-warning">Cihaz-içi öğe</div>
          </dl>

          <form
            :if={@selected.status == "pending" and not viewer_decided?(@selected, @current_user.id)}
            id="approval-pin-form"
            phx-change="pin_change"
            class="mt-4 grid gap-2"
          >
            <label class="text-sm font-medium" for="approval-pin">
              {if @pin_configured?, do: "Onay PIN", else: "Yeni onay PIN oluştur (min 4)"}
            </label>
            <input
              id="approval-pin"
              type="password"
              name="pin"
              value={@pin}
              inputmode="numeric"
              autocomplete="one-time-code"
              class="input input-bordered min-h-11 w-full"
              placeholder="••••"
            />
          </form>

          <div
            :if={@selected.status == "pending" and not viewer_decided?(@selected, @current_user.id)}
            class="mt-3 flex flex-wrap gap-2"
          >
            <button
              id="approve-once"
              type="button"
              class="btn btn-primary min-h-11"
              phx-click="approve_once"
            >
              Bir kez onayla
            </button>
            <button
              id="approve-15"
              type="button"
              class="btn btn-outline min-h-11"
              phx-click="approve_minutes"
              phx-value-minutes="15"
            >
              15 dk
            </button>
            <button
              id="deny-request"
              type="button"
              class="btn btn-ghost min-h-11 text-error"
              phx-click="deny"
            >
              Reddet
            </button>
          </div>
        </div>

        <section id="approvals-pending" class="grid gap-2">
          <h2 class="font-semibold">Bekleyen</h2>
          <p :if={@pending == []} id="approvals-empty" class="text-sm opacity-60">
            Bekleyen istek yok.
          </p>
          <article
            :for={r <- @pending}
            id={"approval-#{r.id}"}
            class="rounded-xl border border-base-300 bg-base-100 p-3"
          >
            <button
              type="button"
              class="w-full text-left"
              phx-click="select"
              phx-value-id={r.id}
            >
              <p class="font-medium">{r.title}</p>
              <p class="text-xs opacity-70">
                {r.agent_name} · {r.scope} · {r.item_kind}
                <span :if={r.flagged_external} class="text-error"> · şüpheli</span>
              </p>
              <p class="mt-1 text-sm opacity-80">{r.purpose}</p>
              <p class="mt-1 text-xs font-semibold">
                {r[:approved_count] || 0} / {r[:required_approvals] || 1}
              </p>
            </button>
          </article>
        </section>

        <section id="approvals-recent" class="grid gap-2">
          <h2 class="font-semibold">Son işlemler</h2>
          <article
            :for={r <- @recent}
            id={"recent-#{r.id}"}
            class="rounded-xl border border-base-300/60 bg-base-100 p-3 text-sm"
          >
            <div class="flex items-start justify-between gap-2">
              <div>
                <p class="font-medium">{r.title}</p>
                <p class="text-xs opacity-60">{r.status} · {r.agent_name}</p>
              </div>
              <button
                :if={r.status in ["approved", "pending"]}
                type="button"
                class="btn btn-ghost btn-xs min-h-11"
                phx-click="revoke"
                phx-value-id={r.id}
              >
                İptal
              </button>
            </div>
          </article>
        </section>

        <section id="vault-audit" class="grid gap-2">
          <h2 class="font-semibold">Kontrol Merkezi · kasa auditi</h2>
          <p class="text-xs opacity-60">Secret değerler burada yok — yalnızca kim / ne / ne zaman.</p>
          <p :if={@audit == []} id="vault-audit-empty" class="text-sm opacity-60">Kayıt yok.</p>
          <article
            :for={e <- @audit}
            id={"audit-#{e.id}"}
            class="rounded-xl border border-base-300/50 bg-base-100 p-3 text-sm"
          >
            <p class="font-medium">{e.action}</p>
            <p class="text-xs opacity-60">
              {e.actor_kind} · {e.tool} · {e.resource_type}:{e.resource_id}
              <%= if e.inserted_at do %>
                · {Calendar.strftime(e.inserted_at, "%d.%m %H:%M")}
              <% end %>
            </p>
          </article>
        </section>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
