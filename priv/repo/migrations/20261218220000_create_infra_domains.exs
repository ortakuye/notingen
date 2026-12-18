defmodule EAnyPanel.Repo.Migrations.CreateInfraDomains do
  use Ecto.Migration

  def change do
    create table(:infra_provider_accounts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :personal_password_id, references(:personal_passwords, on_delete: :nilify_all)
      add :company, :string, null: false
      add :service_kind, :string, null: false, default: "registrar"
      add :website, :string
      add :panel_url, :string
      add :username, :string
      add :login_email, :string
      add :notify_email, :string
      add :customer_no, :string
      add :two_factor, :string, default: "unknown"
      add :recovery_email, :string
      add :support_url, :string
      add :billing_note, :string
      add :verified_on, :date
      add :notes, :string

      timestamps(type: :utc_datetime)
    end

    create index(:infra_provider_accounts, [:user_id])

    create unique_index(:infra_provider_accounts, [:user_id, :company, :login_email],
             name: :infra_provider_accounts_owner_login_index
           )

    alter table(:infra_hosts) do
      add :provider_account_id, references(:infra_provider_accounts, on_delete: :nilify_all)
      add :panel_password_id, references(:personal_passwords, on_delete: :nilify_all)
      add :server_type, :string, default: "vps"
      add :ipv4, :string
      add :ipv6, :string
      add :location, :string
      add :os, :string
      add :cpu, :string
      add :ram, :string
      add :disk, :string
      add :traffic_limit, :string
      add :panel_url, :string
      add :panel_kind, :string
      add :starts_on, :date
      add :expires_on, :date
      add :next_payment_on, :date
      add :monthly_cost, :decimal
      add :yearly_cost, :decimal
      add :currency, :string, default: "USD"
      add :auto_pay, :boolean, default: false
      add :backup_status, :string
    end

    create table(:infra_domains) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :provider_account_id, references(:infra_provider_accounts, on_delete: :nilify_all)
      add :personal_password_id, references(:personal_passwords, on_delete: :nilify_all)
      add :note_id, references(:hub_entries, on_delete: :nilify_all)
      add :name, :string, null: false
      add :status, :string, null: false, default: "active"
      add :purpose, :string
      add :project, :string
      add :category, :string
      add :tags, :string, default: ""
      add :notes, :string
      add :ownership_status, :string, default: "unverified"
      add :evidence_url, :string
      add :registrar, :string
      add :purchased_on, :date
      add :registered_on, :date
      add :renewed_on, :date
      add :expires_on, :date
      add :auto_renew, :boolean, default: false
      add :purchase_price, :decimal
      add :renew_price, :decimal
      add :currency, :string, default: "USD"
      add :invoice_url, :string
      add :dns_provider, :string
      add :nameservers, :string
      add :hosting_provider, :string
      add :cdn, :string
      add :email_provider, :string
      add :github_repo, :string
      add :deploy_platform, :string
      add :subdomains, :string
      add :ssl_issuer, :string
      add :ssl_expires_on, :date
      add :https_ok, :boolean
      add :http_redirect, :boolean
      add :rdap_expires_on, :date
      add :checked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:infra_domains, [:user_id, :name])
    create index(:infra_domains, [:user_id, :expires_on])
    create index(:infra_domains, [:provider_account_id])

    create table(:infra_domain_hosts) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :domain_id, references(:infra_domains, on_delete: :delete_all), null: false
      add :host_id, references(:infra_hosts, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:infra_domain_hosts, [:domain_id, :host_id])
    create index(:infra_domain_hosts, [:user_id])
    create index(:infra_domain_hosts, [:host_id])

    create table(:infra_dns_records) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :domain_id, references(:infra_domains, on_delete: :delete_all), null: false
      add :host_id, references(:infra_hosts, on_delete: :nilify_all)
      add :name, :string, null: false, default: "@"
      add :rtype, :string, null: false
      add :value, :string, null: false
      add :ttl, :integer
      add :priority, :integer
      add :proxied, :boolean, default: false
      add :source, :string, null: false, default: "manual"
      add :checked_at, :utc_datetime
      add :notes, :string

      timestamps(type: :utc_datetime)
    end

    create index(:infra_dns_records, [:domain_id])
    create index(:infra_dns_records, [:user_id])

    create table(:infra_checks) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :domain_id, references(:infra_domains, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :source, :string, null: false
      add :summary, :string
      add :payload, :map, default: %{}
      add :checked_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:infra_checks, [:domain_id, :kind])
  end
end
