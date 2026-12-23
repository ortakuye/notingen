defmodule EAnyPanel.Domains do
  @moduledoc """
  Domain and hosting inventory. One card per domain.
  Passwords stay in personal_passwords. Public checks never overwrite manual fields.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Audit
  alias EAnyPanel.Content
  alias EAnyPanel.Hub
  alias EAnyPanel.Reminders
  alias EAnyPanel.Infra
  alias EAnyPanel.Infra.{Check, DnsRecord, Domain, DomainHost, Host, ProviderAccount}
  alias EAnyPanel.Domains.Probe

  @windows [90, 60, 30, 15, 7, 3, 1]
  @rate_ms 20_000

  def list(user_id, opts \\ []) do
    query = Keyword.get(opts, :q, "") |> to_string() |> String.trim() |> String.downcase()
    filter = Keyword.get(opts, :filter, "all")

    Domain
    |> where([d], d.user_id == ^user_id)
    |> preload([:provider_account, :personal_password, :hosts, :note])
    |> Repo.all()
    |> Enum.map(&ensure_note(user_id, &1))
    |> Enum.filter(&match_query?(&1, query))
    |> Enum.filter(&match_filter?(&1, filter))
    |> Enum.sort_by(&sort_key/1)
  end

  def get(user_id, id) do
    Repo.one(
      from d in Domain,
        where: d.user_id == ^user_id and d.id == ^parse_id(id),
        preload: [
          :personal_password,
          :hosts,
          :dns_records,
          :checks,
          :note,
          provider_account: :personal_password
        ]
    )
    |> maybe_ensure_note(user_id)
  end

  def get_by_note(user_id, note_id) do
    Repo.one(
      from d in Domain,
        where: d.user_id == ^user_id and d.note_id == ^parse_id(note_id),
        preload: [
          :personal_password,
          :hosts,
          :dns_records,
          :checks,
          :note,
          provider_account: :personal_password
        ]
    )
  end

  def get!(user_id, id), do: get(user_id, id) || raise(Ecto.NoResultsError, queryable: Domain)

  def create(user_id, attrs) do
    result =
      %Domain{user_id: user_id}
      |> Domain.changeset(attrs)
      |> Repo.insert()

    with {:ok, domain} <- result do
      domain = ensure_note(user_id, domain)
      Audit.log(user_id, "domain_create", "domain", domain.id, %{}, %{name: domain.name})
      sync_reminders(user_id)
      {:ok, get(user_id, domain.id)}
    end
  end

  def update(user_id, id, attrs) do
    case get(user_id, id) do
      nil ->
        {:error, :not_found}

      domain ->
        case domain |> Domain.changeset(attrs) |> Repo.update() do
          {:ok, updated} ->
            updated = ensure_note(user_id, updated)
            sync_note_title(user_id, updated)
            Audit.log(user_id, "domain_update", "domain", updated.id, %{}, %{name: updated.name})
            sync_reminders(user_id)
            {:ok, get(user_id, updated.id)}

          error ->
            error
        end
    end
  end

  def list_accounts(user_id) do
    Repo.all(
      from a in ProviderAccount,
        where: a.user_id == ^user_id,
        order_by: [asc: a.company, asc: a.login_email],
        preload: [:personal_password, :domains]
    )
  end

  def create_account(user_id, attrs) do
    %ProviderAccount{user_id: user_id}
    |> ProviderAccount.changeset(attrs)
    |> Repo.insert()
  end

  def link_host(user_id, domain_id, host_id) do
    with %Domain{} = domain <- get(user_id, domain_id),
         %Host{} = host <- Infra.get_host(user_id, host_id) do
      %DomainHost{user_id: user_id}
      |> DomainHost.changeset(%{domain_id: domain.id, host_id: host.id})
      |> Repo.insert()
    else
      _ -> {:error, :not_found}
    end
  end

  def domains_for_host(user_id, host_id) do
    Repo.all(
      from d in Domain,
        join: l in DomainHost,
        on: l.domain_id == d.id,
        where: l.user_id == ^user_id and l.host_id == ^parse_id(host_id),
        order_by: [asc: d.name],
        preload: [:note]
    )
    |> Enum.map(&ensure_note(user_id, &1))
  end

  def delete_for_note(user_id, note_id) do
    case get_by_note(user_id, note_id) do
      nil ->
        :ok

      domain ->
        Audit.log(user_id, "domain_delete", "domain", domain.id, %{}, %{name: domain.name})
        Repo.delete(domain)
        :ok
    end
  end

  def note_path(%Domain{note_id: id}) when is_integer(id), do: "/admin/notingen/n/#{id}"
  def note_path(_), do: "/admin/notingen?view=domains"

  def add_dns(user_id, domain_id, attrs) do
    case get(user_id, domain_id) do
      nil ->
        {:error, :not_found}

      domain ->
        %DnsRecord{user_id: user_id, domain_id: domain.id}
        |> DnsRecord.changeset(Map.put(attrs, "source", "manual"))
        |> Repo.insert()
    end
  end

  def check(user_id, domain_id) do
    case get(user_id, domain_id) do
      nil ->
        {:error, :not_found}

      domain ->
        if rate_limited?(user_id, domain.id) do
          {:error, :rate_limited}
        else
          mark_rate(user_id, domain.id)
          run_check(domain)
        end
    end
  end

  def dns_diff(user_id, domain_id) do
    domain = get!(user_id, domain_id)
    stored = Enum.map(domain.dns_records, &record_key/1) |> MapSet.new()

    extras =
      domain.subdomains
      |> to_string()
      |> String.split([",", " ", ";"], trim: true)

    case Probe.dns(domain.name, extras) do
      {:ok, found} ->
        found_keys = Enum.map(found, &record_key/1) |> MapSet.new()

        %{
          added: Enum.reject(found, &MapSet.member?(stored, record_key(&1))),
          missing:
            Enum.filter(domain.dns_records, &(not MapSet.member?(found_keys, record_key(&1)))),
          found: found
        }
    end
  end

  def apply_public_dns(user_id, domain_id) do
    diff = dns_diff(user_id, domain_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Enum.each(diff.added, fn rec ->
      add_public_dns(user_id, domain_id, rec, now)
    end)

    {:ok, dns_diff(user_id, domain_id)}
  end

  def cost_summary(user_id) do
    domains = list(user_id, filter: "all") |> Enum.reject(&(&1.status in ["archived", "sold"]))
    hosts = Infra.list_hosts(user_id)

    domain_costs =
      domains
      |> Enum.filter(& &1.renew_price)
      |> Enum.group_by(&currency/1)
      |> Map.new(fn {cur, rows} -> {cur, sum_decimal(Enum.map(rows, & &1.renew_price))} end)

    host_costs =
      hosts
      |> Enum.map(&host_yearly/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.group_by(&elem(&1, 0))
      |> Map.new(fn {cur, rows} -> {cur, sum_decimal(Enum.map(rows, &elem(&1, 1)))} end)

    unknown_domains = Enum.count(domains, &is_nil(&1.renew_price))
    unknown_hosts = Enum.count(hosts, &is_nil(host_yearly(&1)))

    %{
      domains: domain_costs,
      hosts: host_costs,
      unknown_domains: unknown_domains,
      unknown_hosts: unknown_hosts,
      upcoming: upcoming_payments(domains, hosts)
    }
  end

  def public_map(%Domain{} = domain) do
    account = domain.provider_account

    %{
      id: domain.id,
      name: domain.name,
      status: domain.status,
      registrar: registrar_label(domain),
      registrar_source: domain.registrar_source,
      expires_on: domain.expires_on && Date.to_iso8601(domain.expires_on),
      expires_source: domain.expires_source,
      days_left: Domain.days_left(domain, Date.utc_today()),
      auto_renew: domain.auto_renew,
      dns_provider: domain.dns_provider,
      hosting_provider: domain.hosting_provider,
      email_provider: domain.email_provider,
      ssl_issuer: domain.ssl_issuer,
      ssl_expires_on: domain.ssl_expires_on && Date.to_iso8601(domain.ssl_expires_on),
      contact_email: domain.contact_email,
      login_email: account && account.login_email,
      username: account && account.username,
      account_known: account_known?(domain),
      password_id: domain.personal_password_id || (account && account.personal_password_id),
      password_linked:
        not is_nil(domain.personal_password_id || (account && account.personal_password_id)),
      hosts: Enum.map(domain.hosts || [], &%{id: &1.id, name: &1.name}),
      renew_price: domain.renew_price && Decimal.to_string(domain.renew_price),
      currency: domain.currency,
      ownership_status: domain.ownership_status,
      note_id: domain.note_id
    }
  end

  def registrar_label(%Domain{provider_account: %ProviderAccount{} = account} = domain) do
    present(domain.registrar) || present(account.company)
  end

  def registrar_label(%Domain{} = domain), do: present(domain.registrar)

  def account_identity(%Domain{provider_account: %ProviderAccount{} = account}) do
    cond do
      present(account.username) -> {:username, account.username}
      present(account.login_email) -> {:login_email, account.login_email}
      true -> :unknown
    end
  end

  def account_identity(%Domain{}), do: :unknown

  def account_known?(%Domain{} = domain), do: account_identity(domain) != :unknown

  def unknown?(%Domain{} = domain) do
    is_nil(domain.expires_on) or is_nil(registrar_label(domain)) or not account_known?(domain)
  end

  def urgency(%Domain{} = domain, today \\ Date.utc_today()) do
    case Domain.days_left(domain, today) do
      nil -> :unknown
      days when days < 0 -> :overdue
      days when days <= 30 -> :soon
      days when days <= 90 -> :upcoming
      _ -> :ok
    end
  end

  def expiring(user_id, days) do
    today = Date.utc_today()

    list(user_id)
    |> Enum.filter(fn d ->
      case Domain.days_left(d, today) do
        n when is_integer(n) -> n <= days
        _ -> false
      end
    end)
  end

  def sync_reminders(user_id) do
    today = Date.utc_today()

    list(user_id)
    |> Enum.each(fn domain -> sync_one_reminder(user_id, domain, today, "domain") end)

    Infra.list_hosts(user_id)
    |> Enum.each(fn host ->
      date = host.expires_on || host.next_payment_on

      if date do
        sync_asset_reminder(user_id, "sunucu", host.name, date, today)
      end
    end)

    :ok
  end

  def import_rows(user_id, rows) do
    Enum.reduce(rows, %{created: 0, skipped: 0}, fn row, acc ->
      name = row[:name] || row["name"]

      cond do
        not Probe.hostname?(name || "") ->
          %{acc | skipped: acc.skipped + 1}

        Enum.any?(list(user_id), &(&1.name == name)) ->
          %{acc | skipped: acc.skipped + 1}

        true ->
          attrs = %{
            "name" => name,
            "registrar" => row[:registrar] || row["registrar"],
            "expires_on" => parse_user_date(row[:expires_on] || row["expires_on"]),
            "dns_provider" => row[:dns_provider] || row["dns_provider"],
            "hosting_provider" => row[:hosting_provider] || row["hosting_provider"],
            "status" => normalize_status(row[:status] || row["status"])
          }

          case create(user_id, attrs) do
            {:ok, _} -> %{acc | created: acc.created + 1}
            _ -> %{acc | skipped: acc.skipped + 1}
          end
      end
    end)
  end

  defp run_check(domain) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    extras = String.split(domain.subdomains || "", [",", " "], trim: true)

    dns =
      case Probe.dns(domain.name, extras) do
        {:ok, records} -> records
        _ -> []
      end

    ssl =
      case Probe.ssl(domain.name) do
        {:ok, info} -> info
        _ -> %{}
      end

    rdap =
      case Probe.rdap(domain.name) do
        {:ok, info} -> info
        _ -> %{}
      end

    https_ok =
      case Probe.https_head(domain.name) do
        {:ok, ok} -> ok
        _ -> nil
      end

    redirect =
      case Probe.http_redirect?(domain.name) do
        {:ok, ok} -> ok
        _ -> nil
      end

    # Public findings are stored beside manual fields. Manual expiry/registrar stay.
    {:ok, _} =
      domain
      |> Domain.changeset(%{
        "ssl_issuer" => domain.ssl_issuer || ssl[:issuer],
        "ssl_expires_on" => domain.ssl_expires_on || ssl[:expires_on],
        "https_ok" => https_ok,
        "http_redirect" => redirect,
        "rdap_expires_on" => rdap[:expires_on],
        "nameservers" => domain.nameservers || ns_join(dns),
        "checked_at" => now
      })
      |> Repo.update()

    save_check(domain, "dns", "public-dns", "#{length(dns)} kayıt", %{count: length(dns)}, now)
    save_check(domain, "ssl", "tls", ssl[:issuer] || "yok", stringify_dates(ssl), now)
    save_check(domain, "rdap", "rdap.org", rdap_summary(rdap), stringify_dates(rdap), now)

    {:ok, get(domain.user_id, domain.id)}
  end

  defp save_check(domain, kind, source, summary, payload, now) do
    %Check{user_id: domain.user_id, domain_id: domain.id}
    |> Check.changeset(%{
      kind: kind,
      source: source,
      summary: summary,
      payload: payload,
      checked_at: now
    })
    |> Repo.insert()
  end

  defp add_public_dns(user_id, domain_id, rec, now) do
    %DnsRecord{user_id: user_id, domain_id: domain_id}
    |> DnsRecord.changeset(%{
      "name" => rec.name,
      "rtype" => rec.rtype,
      "value" => rec.value,
      "priority" => rec.priority,
      "source" => "public",
      "checked_at" => now
    })
    |> Repo.insert()
  end

  defp sync_one_reminder(user_id, domain, today, _kind) do
    if domain.expires_on && domain.status in ["active", "candidate"] do
      sync_asset_reminder(user_id, "domain", domain.name, domain.expires_on, today)
    end

    if domain.ssl_expires_on do
      sync_asset_reminder(user_id, "ssl", domain.name, domain.ssl_expires_on, today)
    end
  end

  defp sync_asset_reminder(user_id, kind, name, expires_on, today) do
    days = Date.diff(expires_on, today)
    window = current_window(days)
    title = "Yenileme #{kind}: #{name}"

    existing =
      Reminders.list_open(user_id)
      |> Enum.find(&(&1.title == title))

    cond do
      is_nil(window) ->
        :ok

      existing && reminder_window(existing) == window ->
        :ok

      existing ->
        due = due_at(expires_on, window)

        Reminders.update(user_id, existing.id, %{
          title: title,
          body: body_for(window, days),
          due_at: due
        })

      true ->
        Reminders.create(user_id, %{
          title: title,
          body: body_for(window, days),
          due_at: due_at(expires_on, window)
        })
    end
  end

  defp current_window(days) when days < 0, do: :overdue

  defp current_window(days) do
    @windows
    |> Enum.filter(&(days <= &1))
    |> Enum.min(fn -> nil end)
  end

  defp reminder_window(%{body: body}) do
    cond do
      is_binary(body) and String.contains?(body, "geçmiş") ->
        :overdue

      is_binary(body) ->
        Enum.find(@windows, fn w -> String.contains?(body, "#{w} gün") end)

      true ->
        nil
    end
  end

  defp body_for(:overdue, days), do: "Süresi geçmiş (#{days} gün)."
  defp body_for(window, days), do: "#{window} gün eşiği. Kalan: #{days} gün."

  defp due_at(expires_on, :overdue) do
    DateTime.new!(expires_on, ~T[09:00:00], "Etc/UTC")
  end

  defp due_at(expires_on, window) do
    Date.add(expires_on, -window)
    |> DateTime.new!(~T[09:00:00], "Etc/UTC")
  end

  defp upcoming_payments(domains, hosts) do
    today = Date.utc_today()

    domain_rows =
      Enum.flat_map(domains, fn d ->
        if d.expires_on,
          do: [
            %{
              kind: "domain",
              name: d.name,
              on: d.expires_on,
              amount: d.renew_price,
              currency: d.currency
            }
          ],
          else: []
      end)

    host_rows =
      Enum.flat_map(hosts, fn h ->
        date = h.next_payment_on || h.expires_on

        if date do
          [
            %{
              kind: "host",
              name: h.name,
              on: date,
              amount: h.yearly_cost || h.monthly_cost,
              currency: h.currency
            }
          ]
        else
          []
        end
      end)

    (domain_rows ++ host_rows)
    |> Enum.filter(&(Date.diff(&1.on, today) <= 90))
    |> Enum.sort_by(& &1.on)
  end

  defp host_yearly(host) do
    cond do
      host.yearly_cost -> {currency(host), host.yearly_cost}
      host.monthly_cost -> {currency(host), Decimal.mult(host.monthly_cost, 12)}
      true -> nil
    end
  end

  defp currency(%{currency: cur}) when is_binary(cur) and cur != "", do: String.upcase(cur)
  defp currency(_), do: "USD"

  defp sum_decimal(values) do
    Enum.reduce(values, Decimal.new(0), &Decimal.add(&2, &1))
  end

  defp match_query?(_domain, ""), do: true

  defp match_query?(domain, query) do
    account = domain.provider_account

    [
      domain.name,
      domain.registrar,
      domain.contact_email,
      domain.dns_provider,
      domain.project,
      domain.tags,
      account && account.company,
      account && account.username,
      account && account.login_email
    ]
    |> Enum.any?(fn v -> v && String.contains?(String.downcase(v), query) end)
  end

  defp match_filter?(_domain, "all"), do: true
  defp match_filter?(domain, "candidate"), do: domain.status == "candidate"
  defp match_filter?(domain, "archive"), do: domain.status in ["archived", "sold", "transferred"]
  defp match_filter?(domain, "unknown"), do: unknown?(domain)

  defp match_filter?(domain, "soon") do
    case Domain.days_left(domain, Date.utc_today()) do
      n when is_integer(n) -> n <= 90
      _ -> false
    end
  end

  defp match_filter?(_, _), do: true

  defp sort_key(domain) do
    {urgency_rank(urgency(domain)), domain.expires_on || ~D[9999-12-31], domain.name}
  end

  defp urgency_rank(:overdue), do: 0
  defp urgency_rank(:soon), do: 1
  defp urgency_rank(:unknown), do: 2
  defp urgency_rank(:upcoming), do: 3
  defp urgency_rank(_), do: 4

  defp present(nil), do: nil

  defp present(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp present(_), do: nil

  defp record_key(rec) do
    name = Map.get(rec, :name) || Map.get(rec, "name")
    rtype = Map.get(rec, :rtype) || Map.get(rec, "rtype")
    value = Map.get(rec, :value) || Map.get(rec, "value")
    {name, rtype, value}
  end

  defp ns_join(records) do
    records
    |> Enum.filter(&(&1.rtype == "NS"))
    |> Enum.map(& &1.value)
    |> Enum.uniq()
    |> Enum.join(", ")
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp rdap_summary(%{expires_on: date}) when not is_nil(date), do: "RDAP bitiş #{date}"
  defp rdap_summary(_), do: "RDAP yok"

  defp stringify_dates(map) when is_map(map) do
    Map.new(map, fn
      {k, %Date{} = d} -> {to_string(k), Date.to_iso8601(d)}
      {k, v} -> {to_string(k), v}
    end)
  end

  defp stringify_dates(_), do: %{}

  defp parse_user_date(nil), do: nil
  defp parse_user_date(%Date{} = d), do: d

  defp parse_user_date(value) when is_binary(value) do
    value = String.trim(value)

    cond do
      match?({:ok, _}, Date.from_iso8601(value)) ->
        elem(Date.from_iso8601(value), 1)

      String.match?(value, ~r/^\d{2}\.\d{2}\.\d{4}$/) ->
        [d, m, y] = String.split(value, ".")
        Date.new!(String.to_integer(y), String.to_integer(m), String.to_integer(d))

      true ->
        nil
    end
  rescue
    _ -> nil
  end

  defp normalize_status(nil), do: "active"
  defp normalize_status(""), do: "active"
  defp normalize_status("aday"), do: "candidate"

  defp normalize_status(status)
       when status in ~w(active expired transferred sold candidate archived),
       do: status

  defp normalize_status(_), do: "active"

  defp maybe_ensure_note(nil, _user_id), do: nil
  defp maybe_ensure_note(domain, user_id), do: ensure_note(user_id, domain)

  defp ensure_note(user_id, %Domain{} = domain) do
    domain = Repo.preload(domain, :note)

    cond do
      is_integer(domain.note_id) and match?(%EAnyPanel.HubEntry{}, domain.note) ->
        domain

      true ->
        attach_note(user_id, domain)
    end
  end

  defp attach_note(user_id, %Domain{} = domain) do
    {:ok, page} =
      Content.create_page(user_id, %{"title" => domain.name, "tags" => "domain"})

    body = domain.notes |> to_string() |> String.trim()

    if body != "" do
      {:ok, _} =
        Hub.save(user_id, page.id, %{
          "kind" => "note",
          "title" => domain.name,
          "body" => body,
          "status" => "open",
          "tags" => "domain"
        })
    end

    {:ok, _} =
      Content.insert_block(user_id, page.id, %{
        "type" => "domain",
        "attrs" => %{"domain_id" => domain.id, "name" => domain.name}
      })

    # insert_block rebuilds markdown from blocks; keep the user's note body.
    if body != "" do
      {:ok, _} =
        Hub.save(user_id, page.id, %{
          "kind" => "note",
          "title" => domain.name,
          "body" => body,
          "status" => "open",
          "tags" => "domain"
        })
    end

    {:ok, updated} =
      domain
      |> Domain.changeset(%{"note_id" => page.id})
      |> Repo.update()

    Repo.preload(updated, [:note, :provider_account, :personal_password, :hosts], force: true)
  end

  defp sync_note_title(user_id, %Domain{note_id: note_id, name: name})
       when is_integer(note_id) do
    case Hub.get!(user_id, note_id) do
      page ->
        {:ok, _} =
          Hub.save(user_id, page.id, %{
            "kind" => "note",
            "title" => name,
            "body" => page.body || "",
            "status" => page.status || "open",
            "pinned" => page.pinned,
            "tags" => page.tags || "domain"
          })
    end
  rescue
    Ecto.NoResultsError -> :ok
  end

  defp sync_note_title(_user_id, _domain), do: :ok

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> int
      _ -> 0
    end
  end

  defp rate_table do
    case :ets.whereis(:domain_probe_rate) do
      :undefined -> :ets.new(:domain_probe_rate, [:named_table, :public, :set])
      tid -> tid
    end
  end

  defp rate_limited?(user_id, domain_id) do
    key = {user_id, domain_id}
    now = System.monotonic_time(:millisecond)

    case :ets.lookup(rate_table(), key) do
      [{^key, at}] -> now - at < @rate_ms
      _ -> false
    end
  end

  defp mark_rate(user_id, domain_id) do
    :ets.insert(rate_table(), {{user_id, domain_id}, System.monotonic_time(:millisecond)})
  end
end
