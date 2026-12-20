defmodule EAnyPanelWeb.ApprovalCard do
  @moduledoc """
  Interactive vault_request card for the message thread and Onaylar.
  Never renders secret values.
  """

  use Phoenix.Component
  use Gettext, backend: EAnyPanelWeb.Gettext

  attr :id, :string, required: true
  attr :card, :map, required: true
  attr :pin, :string, default: ""
  attr :pin_configured?, :boolean, default: false
  attr :current_user_id, :integer, required: true
  attr :compact, :boolean, default: false
  attr :pin_event, :string, default: "approval_pin_change"
  attr :approve_event, :string, default: "approval_approve"
  attr :deny_event, :string, default: "approval_deny"

  def card(assigns) do
    card = assigns.card
    pending? = card.status == "pending"
    decided? = viewer_decided?(card, assigns.current_user_id)
    can_act? = pending? and not decided?

    assigns =
      assigns
      |> assign(:pending?, pending?)
      |> assign(:decided?, decided?)
      |> assign(:can_act?, can_act?)
      |> assign(:approved_count, card[:approved_count] || 0)
      |> assign(:required, card[:required_approvals] || 1)

    ~H"""
    <div
      id={@id}
      class={[
        "approval-thread-card mt-2 grid gap-2 rounded-xl border border-warning/40 bg-warning/10 p-3 text-left",
        @compact && "text-sm"
      ]}
    >
      <div class="flex items-start justify-between gap-2">
        <p class="text-sm font-semibold">Onay kartı</p>
        <span id={"#{@id}-status"} class="badge badge-sm">{status_label(@card.status)}</span>
      </div>
      <p class="text-sm font-medium">{@card.title}</p>
      <p :if={@card.purpose not in [nil, ""]} class="text-xs opacity-80">{@card.purpose}</p>
      <dl
        :if={sap_present?(@card)}
        id={"#{@id}-sap"}
        class="grid grid-cols-2 gap-x-3 gap-y-1 rounded-lg bg-base-100/70 p-2 text-xs"
      >
        <div :if={@card[:amount]}>
          <dt class="opacity-60">Tutar</dt>
          <dd class="font-medium">{@card.amount} {@card[:currency]}</dd>
        </div>
        <div :for={{label, value} <- sap_rows(@card)}>
          <dt class="opacity-60">{label}</dt>
          <dd class="font-medium break-all">{value}</dd>
        </div>
      </dl>
      <p id={"#{@id}-quorum"} class="text-sm font-semibold">
        {@approved_count} / {@required}
      </p>
      <ul id={"#{@id}-approvers"} class="grid gap-1 text-xs">
        <li :for={a <- @card[:approvers] || []}>
          {approver_label(a)} · {decision_label(a.status)}
        </li>
      </ul>
      <p :if={@card.status == "expired"} class="text-xs text-warning">Bu istek süresi doldu.</p>
      <p :if={@card.status == "denied"} class="text-xs text-error">Bu istek reddedildi.</p>
      <p :if={@card.status == "approved"} class="text-xs text-success">Eşik doldu, onaylandı.</p>
      <p :if={@decided? and @pending?} class="text-xs opacity-70">Kararınız kaydedildi.</p>

      <form
        :if={@can_act?}
        id={"#{@id}-pin-form"}
        phx-change={@pin_event}
        class="grid gap-2"
      >
        <input type="hidden" name="request_id" value={@card.id} />
        <label class="text-xs font-medium" for={"#{@id}-pin"}>
          {if @pin_configured?, do: "Onay PIN", else: "Yeni onay PIN oluştur (min 4)"}
        </label>
        <input
          id={"#{@id}-pin"}
          type="password"
          name="pin"
          value={@pin}
          inputmode="numeric"
          autocomplete="one-time-code"
          class="input input-bordered min-h-11 w-full"
          placeholder="••••"
        />
      </form>

      <div :if={@can_act?} class="flex flex-wrap gap-2">
        <button
          id={"#{@id}-approve"}
          type="button"
          class="btn btn-primary btn-sm min-h-11"
          phx-click={@approve_event}
          phx-value-id={@card.id}
        >
          Onayla
        </button>
        <button
          id={"#{@id}-deny"}
          type="button"
          class="btn btn-ghost btn-sm min-h-11 text-error"
          phx-click={@deny_event}
          phx-value-id={@card.id}
        >
          Reddet
        </button>
      </div>
    </div>
    """
  end

  defp viewer_decided?(card, user_id) do
    Enum.any?(card[:approvers] || [], fn a ->
      a.user_id == user_id and a.status in ["approved", "denied"]
    end)
  end

  defp approver_label(%{email: email}) when is_binary(email) and email != "", do: email
  defp approver_label(%{user_id: id}), do: "kullanıcı #{id}"
  defp approver_label(_), do: "onaylayan"

  defp decision_label("approved"), do: "onayladı"
  defp decision_label("denied"), do: "reddetti"
  defp decision_label(_), do: "bekliyor"

  defp status_label("pending"), do: "bekliyor"
  defp status_label("approved"), do: "onaylandı"
  defp status_label("denied"), do: "reddedildi"
  defp status_label("expired"), do: "süresi doldu"
  defp status_label("revoked"), do: "iptal"
  defp status_label("used"), do: "kullanıldı"
  defp status_label(other), do: to_string(other || "")

  defp sap_present?(card) do
    sap = card[:sap] || %{}
    is_map(sap) and map_size(sap) > 0
  end

  defp sap_rows(card) do
    sap = card[:sap] || %{}

    [
      {"Şirket", sap["bukrs"]},
      {"Belge", sap["belnr"]},
      {"Yıl", sap["gjahr"]},
      {"F110 tarih", sap["laufd"]},
      {"F110 no", sap["laufi"]},
      {"Tcode", sap["tcode"]},
      {"Satıcı", sap["vendor_code"]},
      {"IBAN", sap["iban"]}
    ]
    |> Enum.reject(fn {_label, value} -> value in [nil, ""] end)
  end
end
