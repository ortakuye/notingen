defmodule EAnyPanelWeb.DomainNote do
  @moduledoc "Domain tracking as a note variant: list filter + structured fields on the note."

  use EAnyPanelWeb, :html

  alias EAnyPanel.Domains
  alias EAnyPanel.Infra.Domain

  attr :domains, :list, required: true
  attr :inventory, :list, default: []
  attr :filter, :string, required: true
  attr :query, :string, required: true
  attr :import_open?, :boolean, default: false
  attr :preview, :any, default: nil
  attr :accounts, :list, required: true
  attr :passwords, :list, required: true

  def index(assigns) do
    ~H"""
    <section id="domains-home" class="grid min-w-0 gap-3">
      <p class="text-sm opacity-70">
        Kayıt firması, hesap, bitiş ve kalan gün bir arada. Ada dokun, notta düzenle.
      </p>

      <div id="domain-attention" class="grid grid-cols-3 gap-2">
        <p id="domain-count-soon" class="rounded-2xl border border-base-300 px-3 py-2 text-center text-xs">
          <span class="block text-base font-semibold">{count_soon(@inventory)}</span>
          90 gün
        </p>
        <p
          id="domain-count-unknown"
          class="rounded-2xl border border-warning/40 px-3 py-2 text-center text-xs"
        >
          <span class="block text-base font-semibold">{count_unknown(@inventory)}</span>
          Bilinmeyen
        </p>
        <p id="domain-count-all" class="rounded-2xl border border-base-300 px-3 py-2 text-center text-xs">
          <span class="block text-base font-semibold">{length(@inventory)}</span>
          Kayıt
        </p>
      </div>

      <div id="domain-filters" class="flex flex-wrap gap-2">
        <.link
          :for={
            {id, label} <- [
              {"all", "Tümü"},
              {"soon", "90 gün"},
              {"unknown", "Bilinmeyen"},
              {"candidate", "Aday"},
              {"archive", "Arşiv"}
            ]
          }
          id={"domain-filter-#{id}"}
          patch={~p"/admin/notingen?#{%{view: "domains", filtre: id}}"}
          class={["btn btn-sm min-h-11", @filter == id && "btn-primary"]}
        >
          {label}
        </.link>
        <.link
          id="domain-import-link"
          patch={~p"/admin/notingen?#{%{view: "domains", ice: "1"}}"}
          class="btn btn-sm min-h-11"
        >
          İçe aktar
        </.link>
      </div>

      <.import_panel :if={@import_open?} preview={@preview} />

      <div id="domains-list" class="grid gap-2">
        <.link
          :for={domain <- @domains}
          id={"domain-card-#{domain.id}"}
          navigate={~p"/admin/notingen/n/#{domain.note_id}"}
          class={[
            "ntg-pin-card grid gap-2 px-4 py-4",
            urgency_card_class(domain)
          ]}
        >
          <div class="flex items-start justify-between gap-2">
            <p class="truncate text-base font-semibold">{domain.name}</p>
            <span class={["shrink-0 text-xs font-semibold", urgency_text_class(domain)]}>
              {days_badge(domain)}
            </span>
          </div>
          <dl class="grid gap-1 text-sm">
            <div class="flex justify-between gap-2">
              <dt class="opacity-60">Kayıt</dt>
              <dd id={"domain-card-registrar-#{domain.id}"} class={unknown_class(registrar_text(domain))}>
                {registrar_text(domain)}
              </dd>
            </div>
            <div class="flex justify-between gap-2">
              <dt class="opacity-60">Hesap</dt>
              <dd id={"domain-card-account-#{domain.id}"} class={unknown_class(account_text(domain))}>
                {account_text(domain)}
              </dd>
            </div>
            <div class="flex justify-between gap-2">
              <dt class="opacity-60">Bitiş</dt>
              <dd id={"domain-card-expiry-#{domain.id}"} class={unknown_class(expiry_date_text(domain))}>
                {expiry_date_text(domain)}
              </dd>
            </div>
          </dl>
          <p class="text-xs opacity-60">
            {status_label(domain.status)} · {ownership_label(domain.ownership_status)}
            <span :if={domain.dns_provider}> · DNS {domain.dns_provider}</span>
            <span :if={domain.hosting_provider}> · Hosting {domain.hosting_provider}</span>
          </p>
        </.link>
        <p :if={@domains == []} id="domains-empty" class="text-sm opacity-60">
          Henüz domain notu yok.
        </p>
      </div>

      <form
        id="new-domain-form"
        phx-submit="create_domain"
        class="grid gap-2 rounded-2xl border border-dashed border-base-300 p-4"
      >
        <p class="text-sm font-semibold">Hızlı ekle</p>
        <input
          id="new-domain-name"
          name="domain[name]"
          class="input input-bordered min-h-11"
          placeholder="ornek.test"
          required
        />
        <input name="domain[registrar]" class="input input-bordered min-h-11" placeholder="Firma" />
        <input name="domain[expires_on]" type="date" class="input input-bordered min-h-11" />
        <button type="submit" class="btn btn-primary min-h-11">Not olarak ekle</button>
      </form>

      <details id="domain-accounts" class="rounded-2xl border border-base-300 p-3">
        <summary class="cursor-pointer text-sm font-semibold">Sağlayıcı üyelikleri</summary>
        <p :for={account <- @accounts} id={"account-#{account.id}"} class="mt-2 text-sm">
          {account.company}
          <span :if={account.username} class="opacity-70">{account.username}</span>
          <span :if={account.login_email} class="opacity-70">{account.login_email}</span>
        </p>
        <form id="new-account-form" phx-submit="create_account" class="mt-3 grid gap-2">
          <input
            name="account[company]"
            class="input input-bordered min-h-11"
            placeholder="Firma"
            required
          />
          <input
            name="account[username]"
            class="input input-bordered min-h-11"
            placeholder="Giriş kullanıcı adı"
          />
          <input
            name="account[login_email]"
            class="input input-bordered min-h-11"
            placeholder="Giriş e-postası"
          />
          <input
            name="account[notify_email]"
            class="input input-bordered min-h-11"
            placeholder="Bildirim e-postası"
          />
          <select name="account[personal_password_id]" class="select select-bordered min-h-11">
            <option value="">Kasa kaydı</option>
            <option :for={pw <- @passwords} value={pw.id}>{pw.title}</option>
          </select>
          <button type="submit" class="btn btn-outline min-h-11">Üyelik ekle</button>
        </form>
      </details>
    </section>
    """
  end

  attr :domain, :map, required: true

  def summary(assigns) do
    account = assigns.domain.provider_account
    password = assigns.domain.personal_password || (account && account.personal_password)
    assigns = assign(assigns, password: password)

    ~H"""
    <div
      id="domain-note-summary"
      class="mb-3 flex min-w-0 flex-wrap items-center gap-2 rounded-2xl border border-base-300 px-3 py-2 text-sm"
    >
      <span id="domain-expiry-summary">{expiry_text(@domain)}</span>
      <span class="opacity-60">·</span>
      <span id="domain-account-summary">{account_text(@domain)}</span>
      <span class="opacity-60">·</span>
      <span id="domain-password-mask-summary">
        {if @password, do: "Kasa bağlı", else: "Kasa bağlı değil"}
      </span>
      <.link id="domain-open-vault-summary" navigate={~p"/admin/passwords"} class="underline">
        Kasada aç
      </.link>
    </div>
    """
  end

  attr :domain, :map, required: true
  attr :hosts, :list, required: true
  attr :passwords, :list, required: true
  attr :accounts, :list, required: true

  def card(assigns) do
    account = assigns.domain.provider_account
    password = assigns.domain.personal_password || (account && account.personal_password)
    assigns = assign(assigns, account: account, password: password)

    ~H"""
    <section id={"domain-detail-#{@domain.id}"} class="mt-4 grid min-w-0 gap-4">
      <p id="domain-note-banner" class="text-sm opacity-70">
        Bu not bir domain kaydı. Şifre kasada kalır.
      </p>

      <div id="domain-access" class="grid gap-2 rounded-2xl border border-base-300 p-4">
        <p class="text-xs font-semibold uppercase tracking-wide opacity-50">Kayıt ve erişim</p>
        <p id="domain-expiry" class={["text-sm font-semibold", urgency_text_class(@domain)]}>
          {expiry_text(@domain)}
        </p>
        <p id="domain-registrar" class="text-sm">
          Kayıt: {registrar_text(@domain)}
          <span class="opacity-60"> · {source_label(@domain.registrar_source)}</span>
        </p>
        <p class="text-sm opacity-70">
          {status_label(@domain.status)} · {ownership_label(@domain.ownership_status)}
        </p>
        <p id="domain-expires-source" class="text-xs opacity-60">
          Bitiş kaynağı: {source_label(@domain.expires_source)}
        </p>
        <.copy_row id="copy-username" label="Giriş kullanıcı adı" value={@account && @account.username} />
        <.copy_row id="copy-email" label="Giriş e-postası" value={@account && @account.login_email} />
        <.copy_row id="copy-contact" label="İletişim e-postası" value={@domain.contact_email} />
        <p class="text-xs opacity-60">
          İletişim e-postası giriş adı değildir. Hesap, kanıt yoksa boş kalır.
        </p>
        <div class="flex items-center gap-2 text-sm">
          <span>Şifre</span>
          <span id="domain-password-mask">
            {if @password, do: "••••••••", else: "Kasa bağlı değil"}
          </span>
        </div>
        <div class="flex flex-wrap gap-2">
          <a
            :if={@account && @account.panel_url}
            id="domain-open-panel"
            href={@account.panel_url}
            target="_blank"
            rel="noreferrer"
            class="btn btn-primary min-h-11"
          >
            Panele git
          </a>
          <.link
            id="domain-open-vault"
            navigate={~p"/admin/passwords"}
            class="btn btn-outline min-h-11"
          >
            Kasada aç
          </.link>
        </div>
      </div>

      <dl id="domain-tech" class="grid gap-1 text-sm">
        <p class="text-xs font-semibold uppercase tracking-wide opacity-50">DNS ve hosting</p>
        <div class="flex justify-between gap-2">
          <dt>DNS</dt>
          <dd>{@domain.dns_provider || "—"}</dd>
        </div>
        <div class="flex justify-between gap-2">
          <dt>Hosting</dt>
          <dd>{@domain.hosting_provider || "—"}</dd>
        </div>
        <div class="flex justify-between gap-2">
          <dt>E-posta</dt>
          <dd>{@domain.email_provider || "—"}</dd>
        </div>
        <div class="flex justify-between gap-2">
          <dt>SSL</dt>
          <dd>{@domain.ssl_issuer || "—"}</dd>
        </div>
      </dl>

      <div class="flex flex-wrap gap-2">
        <button
          id="domain-check"
          type="button"
          phx-click="domain_check"
          class="btn btn-outline min-h-11"
        >
          Kontrol et
        </button>
        <button
          id="domain-dns-fetch"
          type="button"
          phx-click="domain_dns_fetch"
          class="btn btn-outline min-h-11"
        >
          DNS kayıtlarını getir
        </button>
      </div>
      <p class="text-xs opacity-60">
        Public DNS salt okunur. Elle girilen bitiş ezilmez. Şifre nota yazılmaz.
      </p>

      <div id="domain-dns" class="grid gap-1 text-sm">
        <p :for={rec <- @domain.dns_records} id={"dns-#{rec.id}"}>
          {rec.name} {rec.rtype} {rec.value}
        </p>
      </div>

      <div id="domain-hosts" class="grid gap-2">
        <p class="text-sm font-semibold">Sunucular</p>
        <.link
          :for={host <- @domain.hosts}
          id={"domain-host-#{host.id}"}
          navigate={~p"/admin/notingen/sunucular/#{host.id}"}
          class="text-sm underline"
        >
          {host.name}
        </.link>
        <form id="link-host-form" phx-submit="domain_link_host" class="flex gap-2">
          <select name="host_id" class="select select-bordered min-h-11 flex-1">
            <option :for={host <- @hosts} value={host.id}>{host.name}</option>
          </select>
          <button type="submit" class="btn btn-outline min-h-11">Bağla</button>
        </form>
      </div>

      <details id="domain-fields" class="rounded-2xl border border-base-300 p-3" open>
        <summary class="cursor-pointer text-sm font-semibold">Kayıt alanları</summary>
        <form id="domain-edit-form" phx-submit="domain_save" class="mt-3 grid gap-2">
          <input type="hidden" name="domain[name]" value={@domain.name} />
          <select name="domain[status]" class="select select-bordered min-h-11">
            <option
              :for={status <- Domain.statuses()}
              value={status}
              selected={@domain.status == status}
            >
              {status_label(status)}
            </option>
          </select>
          <select name="domain[ownership_status]" class="select select-bordered min-h-11">
            <option
              :for={status <- Domain.ownership_statuses()}
              value={status}
              selected={@domain.ownership_status == status}
            >
              {ownership_label(status)}
            </option>
          </select>
          <input
            name="domain[registrar]"
            value={@domain.registrar}
            class="input input-bordered min-h-11"
            placeholder="Kayıt firması"
          />
          <select name="domain[registrar_source]" class="select select-bordered min-h-11">
            <option value="">Kayıt kaynağı</option>
            <option
              :for={source <- Domain.sources()}
              value={source}
              selected={@domain.registrar_source == source}
            >
              {source_label(source)}
            </option>
          </select>
          <input
            name="domain[expires_on]"
            type="date"
            value={@domain.expires_on && Date.to_iso8601(@domain.expires_on)}
            class="input input-bordered min-h-11"
          />
          <select name="domain[expires_source]" class="select select-bordered min-h-11">
            <option value="">Bitiş kaynağı</option>
            <option
              :for={source <- Domain.sources()}
              value={source}
              selected={@domain.expires_source == source}
            >
              {source_label(source)}
            </option>
          </select>
          <input
            name="domain[contact_email]"
            value={@domain.contact_email}
            class="input input-bordered min-h-11"
            placeholder="İletişim e-postası, giriş adı değil"
          />
          <input
            name="domain[evidence_url]"
            value={@domain.evidence_url}
            class="input input-bordered min-h-11"
            placeholder="Kanıt bağlantısı"
          />
          <input
            name="domain[dns_provider]"
            value={@domain.dns_provider}
            class="input input-bordered min-h-11"
            placeholder="DNS"
          />
          <input
            name="domain[hosting_provider]"
            value={@domain.hosting_provider}
            class="input input-bordered min-h-11"
            placeholder="Hosting"
          />
          <input
            name="domain[email_provider]"
            value={@domain.email_provider}
            class="input input-bordered min-h-11"
            placeholder="E-posta"
          />
          <input
            name="domain[project]"
            value={@domain.project}
            class="input input-bordered min-h-11"
            placeholder="Proje"
          />
          <input
            name="domain[renew_price]"
            value={@domain.renew_price}
            class="input input-bordered min-h-11"
            placeholder="Yenileme ücreti"
          />
          <select name="domain[currency]" class="select select-bordered min-h-11">
            <option :for={cur <- ~w(TRY USD EUR)} value={cur} selected={@domain.currency == cur}>
              {cur}
            </option>
          </select>
          <select name="domain[provider_account_id]" class="select select-bordered min-h-11">
            <option value="">Üyelik</option>
            <option
              :for={account <- @accounts}
              value={account.id}
              selected={@domain.provider_account_id == account.id}
            >
              {account_option(account)}
            </option>
          </select>
          <select name="domain[personal_password_id]" class="select select-bordered min-h-11">
            <option value="">Kasa</option>
            <option
              :for={pw <- @passwords}
              value={pw.id}
              selected={@domain.personal_password_id == pw.id}
            >
              {pw.title}
            </option>
          </select>
          <button type="submit" class="btn btn-primary min-h-11">Kaydet</button>
        </form>
      </details>

      <div
        :if={
          @domain.rdap_expires_on && @domain.expires_on &&
            @domain.rdap_expires_on != @domain.expires_on
        }
        id="domain-rdap-diff"
        class="text-sm"
      >
        RDAP bitiş {Calendar.strftime(@domain.rdap_expires_on, "%d.%m.%Y")} · kayıtlı {Calendar.strftime(
          @domain.expires_on,
          "%d.%m.%Y"
        )}
      </div>
    </section>
    """
  end

  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :value, :string, default: nil

  defp copy_row(assigns) do
    ~H"""
    <div class="flex items-center justify-between gap-2 text-sm">
      <span>{@label}: {@value || "—"}</span>
      <button
        :if={@value}
        id={@id}
        type="button"
        phx-hook="CopyButton"
        data-copy={@value}
        class="btn btn-ghost btn-sm min-h-11"
        aria-label={"#{@label} kopyala"}
      >
        Kopyala
      </button>
    </div>
    """
  end

  attr :preview, :any, default: nil

  defp import_panel(assigns) do
    ~H"""
    <section id="domain-import" class="grid gap-3">
      <p class="text-sm opacity-70">
        CSV yapıştır. Önizleme ve mükerrer kontrolünden sonra onayla. Şifre sütunu alınmaz.
      </p>
      <form id="domain-import-form" phx-submit="preview_import" class="grid gap-2">
        <textarea
          id="domain-import-text"
          name="inventory[text]"
          class="textarea textarea-bordered min-h-40"
          placeholder="domain,registrar,expires_on"
        ></textarea>
        <button type="submit" class="btn btn-outline min-h-11">Önizle</button>
      </form>
      <div :if={@preview} id="domain-import-preview" class="grid gap-1 text-sm">
        <p :for={row <- @preview} id={"import-row-#{String.replace(row.name, ".", "-")}"}>
          {row.name}
          <span :if={row.duplicate?}> · zaten var</span>
          <span :if={not row.valid?}> · geçersiz</span>
        </p>
        <button
          id="domain-import-confirm"
          type="button"
          phx-click="confirm_import"
          class="btn btn-primary min-h-11"
        >
          Onayla ve ekle
        </button>
      </div>
    </section>
    """
  end

  def status_label("active"), do: "Aktif"
  def status_label("expired"), do: "Süresi dolmuş"
  def status_label("transferred"), do: "Transfer"
  def status_label("sold"), do: "Satılmış"
  def status_label("candidate"), do: "Aday"
  def status_label("archived"), do: "Arşiv"
  def status_label(other), do: other

  def ownership_label("verified"), do: "Sahiplik doğrulandı"
  def ownership_label("pending"), do: "Sahiplik bekliyor"
  def ownership_label("unverified"), do: "Sahiplik doğrulanmadı"
  def ownership_label(_), do: "Sahiplik doğrulanmadı"

  def source_label("user_list"), do: "kullanıcı listesi"
  def source_label("email"), do: "e-posta"
  def source_label("rdap"), do: "RDAP"
  def source_label("whois"), do: "WHOIS"
  def source_label("manual"), do: "elle"
  def source_label("panel"), do: "panel"
  def source_label("unknown"), do: "kaynak yok"
  def source_label(_), do: "kaynak yok"

  def expiry_text(%{expires_on: nil}), do: "Bitiş bilinmiyor"

  def expiry_text(domain) do
    days = Domain.days_left(domain, Date.utc_today())
    "Bitiş: #{Calendar.strftime(domain.expires_on, "%d.%m.%Y")} · #{days_phrase(days)}"
  end

  defp expiry_date_text(%{expires_on: nil}), do: "Bitiş bilinmiyor"

  defp expiry_date_text(domain) do
    Calendar.strftime(domain.expires_on, "%d.%m.%Y")
  end

  defp days_badge(domain) do
    case Domain.days_left(domain, Date.utc_today()) do
      nil -> "Bilinmiyor"
      days -> days_phrase(days)
    end
  end

  defp days_phrase(days) when days < 0, do: "süresi geçmiş"
  defp days_phrase(0), do: "bugün bitiyor"
  defp days_phrase(days), do: "#{days} gün"

  defp registrar_text(domain), do: Domains.registrar_label(domain) || "Firma bilinmiyor"

  defp account_text(domain) do
    case Domains.account_identity(domain) do
      {:username, value} -> value
      {:login_email, value} -> value
      :unknown -> "Hesap bilinmiyor"
    end
  end

  defp account_option(account) do
    login = account.username || account.login_email
    if login, do: "#{account.company} · #{login}", else: account.company
  end

  defp unknown_class("Firma bilinmiyor"), do: "font-semibold text-warning"
  defp unknown_class("Hesap bilinmiyor"), do: "font-semibold text-warning"
  defp unknown_class("Bitiş bilinmiyor"), do: "font-semibold text-warning"
  defp unknown_class(_), do: nil

  defp urgency_card_class(domain) do
    case Domains.urgency(domain) do
      :overdue -> "border-error"
      :soon -> "border-warning"
      :unknown -> "border-warning/50"
      :upcoming -> "border-warning/30"
      _ -> nil
    end
  end

  defp urgency_text_class(domain) do
    case Domains.urgency(domain) do
      :overdue -> "text-error"
      :soon -> "text-warning"
      :unknown -> "text-warning"
      :upcoming -> "text-warning"
      _ -> "opacity-70"
    end
  end

  defp count_soon(domains) do
    Enum.count(domains, fn domain ->
      Domains.urgency(domain) in [:overdue, :soon, :upcoming]
    end)
  end

  defp count_unknown(domains), do: Enum.count(domains, &Domains.unknown?/1)
end
