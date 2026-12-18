defmodule EAnyPanel.Infra.Domain do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(active expired transferred sold candidate archived)
  @ownership ~w(unverified pending verified)

  schema "infra_domains" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :provider_account, EAnyPanel.Infra.ProviderAccount
    belongs_to :personal_password, EAnyPanel.PersonalPassword
    belongs_to :note, EAnyPanel.HubEntry

    field :name, :string
    field :status, :string, default: "active"
    field :purpose, :string
    field :project, :string
    field :category, :string
    field :tags, :string, default: ""
    field :notes, :string
    field :ownership_status, :string, default: "unverified"
    field :evidence_url, :string
    field :registrar, :string
    field :purchased_on, :date
    field :registered_on, :date
    field :renewed_on, :date
    field :expires_on, :date
    field :auto_renew, :boolean, default: false
    field :purchase_price, :decimal
    field :renew_price, :decimal
    field :currency, :string, default: "USD"
    field :invoice_url, :string
    field :dns_provider, :string
    field :nameservers, :string
    field :hosting_provider, :string
    field :cdn, :string
    field :email_provider, :string
    field :github_repo, :string
    field :deploy_platform, :string
    field :subdomains, :string
    field :ssl_issuer, :string
    field :ssl_expires_on, :date
    field :https_ok, :boolean
    field :http_redirect, :boolean
    field :rdap_expires_on, :date
    field :checked_at, :utc_datetime

    many_to_many :hosts, EAnyPanel.Infra.Host,
      join_through: "infra_domain_hosts",
      join_keys: [domain_id: :id, host_id: :id]

    has_many :dns_records, EAnyPanel.Infra.DnsRecord
    has_many :checks, EAnyPanel.Infra.Check

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses

  def changeset(domain, attrs) do
    domain
    |> cast(attrs, [
      :name,
      :status,
      :purpose,
      :project,
      :category,
      :tags,
      :notes,
      :ownership_status,
      :evidence_url,
      :registrar,
      :purchased_on,
      :registered_on,
      :renewed_on,
      :expires_on,
      :auto_renew,
      :purchase_price,
      :renew_price,
      :currency,
      :invoice_url,
      :provider_account_id,
      :personal_password_id,
      :note_id,
      :dns_provider,
      :nameservers,
      :hosting_provider,
      :cdn,
      :email_provider,
      :github_repo,
      :deploy_platform,
      :subdomains,
      :ssl_issuer,
      :ssl_expires_on,
      :https_ok,
      :http_redirect,
      :rdap_expires_on,
      :checked_at
    ])
    |> update_change(:name, &normalize_name/1)
    |> validate_required([:name, :status])
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:ownership_status, @ownership)
    |> validate_format(
      :name,
      ~r/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/
    )
    |> validate_length(:name, max: 253)
    |> unique_constraint([:user_id, :name])
  end

  def days_left(%__MODULE__{expires_on: nil}, _today), do: nil

  def days_left(%__MODULE__{expires_on: expires_on}, today) do
    Date.diff(expires_on, today)
  end

  defp normalize_name(nil), do: nil

  defp normalize_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.downcase()
    |> String.replace_prefix("https://", "")
    |> String.replace_prefix("http://", "")
    |> String.split("/", parts: 2)
    |> hd()
    |> String.trim_trailing(".")
  end

  defp normalize_name(name), do: name
end
