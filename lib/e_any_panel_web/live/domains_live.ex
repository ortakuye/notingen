defmodule EAnyPanelWeb.DomainsLive do
  @moduledoc "Domain card: registrar, access, expiry, DNS, servers. Secrets stay in the vault."

  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Domains, Infra, PersonalPasswords}
  alias EAnyPanel.Domains.Import
  alias EAnyPanel.Infra.Domain

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if user.role == "admin" do
      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "Domainler",
         domain: nil,
         filter: "all",
         query: "",
         view: "cards",
         preview: nil,
         costs: nil,
         accounts: [],
         hosts: [],
         passwords: []
       )}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu alan yalnızca yönetici içindir.")
       |> redirect(to: ~p"/admin/notingen")}
    end
  end

  def handle_params(params, _uri, socket) do
    user_id = socket.assigns.current_user.id
    _ = Domains.sync_reminders(user_id)

    socket =
      socket
      |> assign(
        filter: params["filtre"] || "all",
        query: params["q"] || socket.assigns.query,
        view: params["gorunum"] || "cards"
      )
      |> load_lists()

    socket =
      case socket.assigns.live_action do
        :show ->
          domain = Domains.get!(user_id, params["id"])
          assign(socket, domain: domain, page_title: domain.name)

        :import ->
          assign(socket, domain: nil, page_title: "İçe aktar")

        _ ->
          assign(socket,
            domain: nil,
            page_title: "Domainler",
            costs: Domains.cost_summary(user_id)
          )
      end

    {:noreply, socket}
  end

  def handle_event("search", %{"q" => q}, socket) do
    {:noreply,
     push_patch(socket,
       to:
         ~p"/admin/notingen/domainler?#{%{q: q, filtre: socket.assigns.filter, gorunum: socket.assigns.view}}"
     )}
  end

  def handle_event("create", %{"domain" => attrs}, socket) do
    case Domains.create(socket.assigns.current_user.id, attrs) do
      {:ok, domain} ->
        {:noreply, push_navigate(socket, to: ~p"/admin/notingen/domainler/#{domain.id}")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Domain eklenemedi.")}
    end
  end

  def handle_event("save", %{"domain" => attrs}, socket) do
    case Domains.update(socket.assigns.current_user.id, socket.assigns.domain.id, attrs) do
      {:ok, domain} ->
        {:noreply, socket |> assign(:domain, domain) |> put_flash(:info, "Kaydedildi.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kaydedilemedi.")}
    end
  end

  def handle_event("check", _, socket) do
    case Domains.check(socket.assigns.current_user.id, socket.assigns.domain.id) do
      {:ok, domain} ->
        {:noreply,
         socket
         |> assign(:domain, domain)
         |> put_flash(:info, "Kontrol bitti. Elle girilen bitiş tarihi değişmedi.")}

      {:error, :rate_limited} ->
        {:noreply, put_flash(socket, :error, "Biraz bekle, kontrol çok sık.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kontrol yapılamadı.")}
    end
  end

  def handle_event("dns_fetch", _, socket) do
    case Domains.apply_public_dns(socket.assigns.current_user.id, socket.assigns.domain.id) do
      {:ok, _diff} ->
        domain = Domains.get!(socket.assigns.current_user.id, socket.assigns.domain.id)

        {:noreply,
         socket
         |> assign(:domain, domain)
         |> put_flash(:info, "Public DNS eklendi. Eski kayıtlar silinmedi.")}

      _ ->
        {:noreply, put_flash(socket, :error, "DNS alınamadı.")}
    end
  end

  def handle_event("link_host", %{"host_id" => host_id}, socket) do
    _ = Domains.link_host(socket.assigns.current_user.id, socket.assigns.domain.id, host_id)
    domain = Domains.get!(socket.assigns.current_user.id, socket.assigns.domain.id)
    {:noreply, assign(socket, :domain, domain)}
  end

  def handle_event("create_account", %{"account" => attrs}, socket) do
    case Domains.create_account(socket.assigns.current_user.id, attrs) do
      {:ok, _} ->
        {:noreply, socket |> load_lists() |> put_flash(:info, "Üyelik kaydedildi.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Üyelik eklenemedi.")}
    end
  end

  def handle_event("preview_import", %{"inventory" => %{"text" => text}}, socket) do
    case Import.preview(socket.assigns.current_user.id, "envanter.csv", text) do
      {:ok, preview} -> {:noreply, assign(socket, :preview, preview)}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Dosya okunamadı.")}
    end
  end

  def handle_event("confirm_import", _, socket) do
    rows = Enum.filter(socket.assigns.preview || [], &(&1.valid? and not &1.duplicate?))
    result = Domains.import_rows(socket.assigns.current_user.id, rows)

    {:noreply,
     socket
     |> put_flash(:info, "#{result.created} kayıt eklendi, #{result.skipped} atlandı.")
     |> push_navigate(to: ~p"/admin/notingen/domainler")}
  end

  defp load_lists(socket) do
    user_id = socket.assigns.current_user.id

    assign(socket,
      domains: Domains.list(user_id, q: socket.assigns.query, filter: socket.assigns.filter),
      accounts: Domains.list_accounts(user_id),
      hosts: Infra.list_hosts(user_id),
      passwords: PersonalPasswords.list(user_id)
    )
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="domains"
      title={@page_title}
      show_fab={false}
      compact_header={not is_nil(@domain)}
    >
      <:actions>
        <.link
          :if={@domain || @live_action == :import}
          id="domains-back"
          navigate={~p"/admin/notingen/domainler"}
          class="ntg-icon-btn"
          aria-label="Liste"
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.link>
      </:actions>

      <%= cond do %>
        <% @live_action == :import -> %>
          <.import_panel preview={@preview} />
        <% @domain -> %>
          <.domain_card domain={@domain} hosts={@hosts} passwords={@passwords} accounts={@accounts} />
        <% true -> %>
          <.domain_index
            domains={@domains}
            filter={@filter}
            query={@query}
            view={@view}
            costs={@costs}
            accounts={@accounts}
            passwords={@passwords}
          />
      <% end %>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  attr :domains, :list, required: true
  attr :filter, :string, required: true
  attr :query, :string, required: true
  attr :view, :string, required: true
  attr :costs, :map, default: nil
  attr :accounts, :list, required: true
  attr :passwords, :list, required: true

  defp domain_index(assigns) do
    ~H"""
    <section id="domains-home" class="grid min-w-0 gap-4">
      <p class="text-sm opacity-70">Bir alan adına dokun. Kayıt, kasa, DNS ve sunucu aynı kartta.</p>

      <form id="domain-search" phx-change="search" class="min-w-0">
        <input
          id="domain-search-input"
          type="search"
          name="q"
          value={@query}
          phx-debounce="200"
          class="input input-bordered min-h-11 w-full"
          placeholder="Domain, firma, proje"
        />
      </form>

      <div id="domain-filters" class="flex flex-wrap gap-2">
        <.link
          :for={
            {id, label} <- [
              {"all", "Tümü"},
              {"soon", "90 gün"},
              {"candidate", "Aday"},
              {"archive", "Arşiv"}
            ]
          }
          id={"domain-filter-#{id}"}
          patch={~p"/admin/notingen/domainler?filtre=#{id}"}
          class={["btn btn-sm min-h-11", @filter == id && "btn-primary"]}
        >
          {label}
        </.link>
        <.link
          id="domain-view-table"
          patch={~p"/admin/notingen/domainler?gorunum=tablo"}
          class="btn btn-sm min-h-11"
        >
          Tablo
        </.link>
        <.link
          id="domain-import-link"
          navigate={~p"/admin/notingen/domainler/ice-aktar"}
          class="btn btn-sm min-h-11"
        >
          İçe aktar
        </.link>
      </div>

      <div :if={@costs} id="domain-costs" class="rounded-2xl border border-base-300 p-3 text-sm">
        <p class="font-semibold">Maliyet</p>
        <p :for={{cur, amount} <- @costs.domains}>Domain {cur}: {Decimal.to_string(amount)}</p>
        <p :for={{cur, amount} <- @costs.hosts}>Sunucu {cur}: {Decimal.to_string(amount)}</p>
        <p :if={@costs.unknown_domains > 0} class="opacity-70">
          Fiyatı bilinmeyen domain: {@costs.unknown_domains}
        </p>
      </div>

      <div :if={@view != "tablo"} id="domains-list" class="grid gap-2">
        <.link
          :for={domain <- @domains}
          id={"domain-card-#{domain.id}"}
          navigate={~p"/admin/notingen/domainler/#{domain.id}"}
          class="ntg-pin-card grid gap-1 px-4 py-4"
        >
          <div class="flex items-center justify-between gap-2">
            <p class="truncate text-base font-semibold">{domain.name}</p>
            <span class="text-xs opacity-70">{status_label(domain.status)}</span>
          </div>
          <p class="truncate text-xs opacity-60">
            {domain.registrar || "Firma yok"} · {expiry_text(domain)}
          </p>
        </.link>
        <p :if={@domains == []} id="domains-empty" class="text-sm opacity-60">Henüz domain yok.</p>
      </div>

      <div :if={@view == "tablo"} id="domains-table" class="overflow-x-auto">
        <table class="table table-sm">
          <thead>
            <tr>
              <th>Domain</th>
              <th>Firma</th>
              <th>Bitiş</th>
            </tr>
          </thead>
          <tbody>
            <tr :for={domain <- @domains} id={"domain-row-#{domain.id}"}>
              <td>
                <.link navigate={~p"/admin/notingen/domainler/#{domain.id}"}>{domain.name}</.link>
              </td>
              <td>{domain.registrar}</td>
              <td>{expiry_text(domain)}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <form
        id="new-domain-form"
        phx-submit="create"
        class="grid gap-2 rounded-2xl border border-dashed border-base-300 p-4"
      >
        <p class="text-sm font-semibold">Hızlı ekle</p>
        <input
          id="new-domain-name"
          name="domain[name]"
          class="input input-bordered min-h-11"
          placeholder="ornek.com"
          required
        />
        <input name="domain[registrar]" class="input input-bordered min-h-11" placeholder="Firma" />
        <input name="domain[expires_on]" type="date" class="input input-bordered min-h-11" />
        <button type="submit" class="btn btn-primary min-h-11">Ekle</button>
      </form>

      <section id="domain-accounts" class="grid gap-2">
        <h2 class="text-sm font-semibold">Sağlayıcı üyelikleri</h2>
        <p :for={account <- @accounts} id={"account-#{account.id}"} class="text-sm">
          {account.company}
          <span :if={account.login_email}> ·   {account.login_email}</span>
        </p>
        <form id="new-account-form" phx-submit="create_account" class="grid gap-2">
          <input
            name="account[company]"
            class="input input-bordered min-h-11"
            placeholder="Firma"
            required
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
      </section>
    </section>
    """
  end

  attr :domain, :map, required: true
  attr :hosts, :list, required: true
  attr :passwords, :list, required: true
  attr :accounts, :list, required: true

  defp domain_card(assigns) do
    account = assigns.domain.provider_account
    password = assigns.domain.personal_password || (account && account.personal_password)
    assigns = assign(assigns, account: account, password: password)

    ~H"""
    <section id={"domain-detail-#{@domain.id}"} class="grid min-w-0 gap-4">
      <header class="grid gap-1">
        <div class="flex items-center justify-between gap-2">
          <h2 class="ntg-page-title is-compact truncate">{@domain.name}</h2>
          <span id="domain-status">{status_label(@domain.status)}</span>
        </div>
        <p class="text-sm opacity-70">{@domain.registrar || "Firma yok"}</p>
        <p id="domain-expiry" class="text-sm">{expiry_text(@domain)}</p>
      </header>

      <div id="domain-access" class="grid gap-2 rounded-2xl border border-base-300 p-4">
        <p class="text-xs font-semibold uppercase tracking-wide opacity-50">Kayıt ve erişim</p>
        <.copy_row id="copy-username" label="Kullanıcı" value={@account && @account.username} />
        <.copy_row id="copy-email" label="E-posta" value={@account && @account.login_email} />
        <div class="flex items-center justify-between gap-2 text-sm">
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
        <button id="domain-check" type="button" phx-click="check" class="btn btn-outline min-h-11">
          Kontrol et
        </button>
        <button
          id="domain-dns-fetch"
          type="button"
          phx-click="dns_fetch"
          class="btn btn-outline min-h-11"
        >
          DNS kayıtlarını getir
        </button>
      </div>
      <p class="text-xs opacity-60">
        Public DNS salt okunur. Tam zone listesi için sağlayıcı gerekir. Elle girilen bitiş ezilmez.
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
        <form id="link-host-form" phx-submit="link_host" class="flex gap-2">
          <select name="host_id" class="select select-bordered min-h-11 flex-1">
            <option :for={host <- @hosts} value={host.id}>{host.name}</option>
          </select>
          <button type="submit" class="btn btn-outline min-h-11">Bağla</button>
        </form>
      </div>

      <form id="domain-edit-form" phx-submit="save" class="grid gap-2">
        <p class="text-sm font-semibold">Düzenle</p>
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
        <input
          name="domain[registrar]"
          value={@domain.registrar}
          class="input input-bordered min-h-11"
          placeholder="Firma"
        />
        <input
          name="domain[expires_on]"
          type="date"
          value={@domain.expires_on && Date.to_iso8601(@domain.expires_on)}
          class="input input-bordered min-h-11"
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
            {account.company}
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
        <textarea name="domain[notes]" class="textarea textarea-bordered" placeholder="Not">{@domain.notes}</textarea>
        <button type="submit" class="btn btn-primary min-h-11">Kaydet</button>
      </form>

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

  defp status_label("active"), do: "Aktif"
  defp status_label("expired"), do: "Süresi dolmuş"
  defp status_label("transferred"), do: "Transfer"
  defp status_label("sold"), do: "Satılmış"
  defp status_label("candidate"), do: "Aday"
  defp status_label("archived"), do: "Arşiv"
  defp status_label(other), do: other

  defp expiry_text(%{expires_on: nil}), do: "Bitiş yok"

  defp expiry_text(domain) do
    days = Domain.days_left(domain, Date.utc_today())
    "Bitiş: #{Calendar.strftime(domain.expires_on, "%d.%m.%Y")} · #{days} gün"
  end
end
