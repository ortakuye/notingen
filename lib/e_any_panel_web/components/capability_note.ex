defmodule EAnyPanelWeb.CapabilityNote do
  @moduledoc "Optional note actions. Hidden unless the matching module is on."
  use EAnyPanelWeb, :html

  attr :note, :map, required: true
  attr :caps, :map, required: true
  attr :guest_share_url, :string, default: nil
  attr :blocks, :list, default: []

  def panel(assigns) do
    ~H"""
    <section
      :if={@caps.guest_approvals or @caps.live_triggers}
      id="note-capability-panel"
      class="mt-4 grid gap-3"
    >
      <div
        :if={@caps.guest_approvals}
        id="guest-share-box"
        class="rounded-2xl border border-base-300 p-3"
      >
        <p class="text-sm font-medium">Misafir onay linki</p>
        <p class="mt-1 text-xs opacity-60">Üyelik gerekmez. Şifre blokları paylaşılmaz.</p>
        <.form
          for={to_form(%{"signature_tier" => "pin"}, as: :guest_share)}
          id="guest-share-form"
          phx-submit="create_guest_share"
          class="mt-2 grid gap-2"
        >
          <input type="hidden" name="guest_share[ready]" value="1" />
          <label class="flex items-center gap-2 text-sm">
            <input type="checkbox" name="guest_share[include_body]" value="true" />
            Not metnini de göster (maskelenir)
          </label>
          <div :if={@blocks != []} class="grid gap-1">
            <label :for={block <- @blocks} class="flex items-center gap-2 text-xs">
              <input
                :if={block.type not in ["password", "domain"]}
                type="checkbox"
                name="guest_share[allowed_block_ids][]"
                value={block.id}
              />
              <span :if={block.type not in ["password", "domain"]}>{block.type}</span>
            </label>
          </div>
          <select name="guest_share[signature_tier]" class="select select-bordered select-sm">
            <option value="pin">PIN / tek dokunuş</option>
            <option value="wet">Islak imza</option>
            <option value="scanned">Taranmış belge</option>
            <option value="esign">E-imza yükleme</option>
          </select>
          <button
            id="guest-share-create"
            type="submit"
            class="btn btn-outline btn-sm min-h-11"
            phx-disable-with="Oluşturuluyor…"
          >
            Link oluştur
          </button>
        </.form>
        <p :if={@guest_share_url} id="guest-share-url" class="mt-2 break-all text-xs">
          {@guest_share_url}
        </p>
      </div>

      <div
        :if={@caps.live_triggers}
        id="live-trigger-box"
        class="rounded-2xl border border-base-300 p-3"
      >
        <p class="text-sm font-medium">Canlı kural</p>
        <.form
          for={to_form(%{}, as: :trigger)}
          id="live-trigger-form"
          phx-submit="create_live_trigger"
          class="mt-2 grid gap-2"
        >
          <select name="trigger[kind]" class="select select-bordered select-sm">
            <option value="date_before">Tarihten N gün önce</option>
            <option value="price_threshold">Fiyat eşiği</option>
            <option value="recurring">Tekrarlayan kontrol</option>
          </select>
          <input
            name="trigger[days_before]"
            type="number"
            value="3"
            class="input input-bordered input-sm"
          />
          <input name="trigger[due_at]" type="date" class="input input-bordered input-sm" />
          <input
            name="trigger[threshold]"
            type="text"
            placeholder="Fiyat eşiği"
            class="input input-bordered input-sm"
          />
          <input
            name="trigger[interval_hours]"
            type="number"
            value="24"
            class="input input-bordered input-sm"
          />
          <button id="live-trigger-save" type="submit" class="btn btn-outline btn-sm min-h-11">
            Kuralı ekle
          </button>
        </.form>
      </div>
    </section>
    """
  end
end
