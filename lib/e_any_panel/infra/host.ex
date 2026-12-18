defmodule EAnyPanel.Infra.Host do
  use Ecto.Schema
  import Ecto.Changeset

  @providers ~w(kimsufi hetzner ovh aws local other racknerd contabo digitalocean vercel oracle)
  @server_types ~w(vps vds dedicated shared cloud serverless)

  schema "infra_hosts" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :personal_password, EAnyPanel.PersonalPassword
    belongs_to :panel_password, EAnyPanel.PersonalPassword
    belongs_to :provider_account, EAnyPanel.Infra.ProviderAccount

    field :name, :string
    field :provider, :string, default: "other"
    field :hostname, :string
    field :ssh_host, :string
    field :ssh_port, :integer, default: 22
    field :ssh_user, :string
    field :metrics_url, :string
    field :status_url, :string
    field :portainer_url, :string
    field :logs_url, :string
    # Inventory hints only — not secrets (passwords stay in personal_passwords / Vaultwarden).
    field :notes, :string
    field :sort_order, :integer, default: 0
    field :server_type, :string, default: "vps"
    field :ipv4, :string
    field :ipv6, :string
    field :location, :string
    field :os, :string
    field :cpu, :string
    field :ram, :string
    field :disk, :string
    field :traffic_limit, :string
    field :panel_url, :string
    field :panel_kind, :string
    field :starts_on, :date
    field :expires_on, :date
    field :next_payment_on, :date
    field :monthly_cost, :decimal
    field :yearly_cost, :decimal
    field :currency, :string, default: "USD"
    field :auto_pay, :boolean, default: false
    field :backup_status, :string

    has_many :services, EAnyPanel.Infra.Service, preload_order: [asc: :sort_order, asc: :id]

    many_to_many :domains, EAnyPanel.Infra.Domain,
      join_through: "infra_domain_hosts",
      join_keys: [host_id: :id, domain_id: :id]

    timestamps(type: :utc_datetime)
  end

  def providers, do: @providers

  def changeset(host, attrs) do
    host
    |> cast(attrs, [
      :name,
      :provider,
      :hostname,
      :ssh_host,
      :ssh_port,
      :ssh_user,
      :personal_password_id,
      :metrics_url,
      :status_url,
      :portainer_url,
      :logs_url,
      :notes,
      :sort_order,
      :provider_account_id,
      :panel_password_id,
      :server_type,
      :ipv4,
      :ipv6,
      :location,
      :os,
      :cpu,
      :ram,
      :disk,
      :traffic_limit,
      :panel_url,
      :panel_kind,
      :starts_on,
      :expires_on,
      :next_payment_on,
      :monthly_cost,
      :yearly_cost,
      :currency,
      :auto_pay,
      :backup_status
    ])
    |> update_change(:name, &trim/1)
    |> update_change(:hostname, &blank_to_nil/1)
    |> update_change(:ssh_host, &blank_to_nil/1)
    |> update_change(:ssh_user, &blank_to_nil/1)
    |> update_change(:notes, &blank_to_nil/1)
    |> update_change(:metrics_url, &blank_to_nil/1)
    |> update_change(:status_url, &blank_to_nil/1)
    |> update_change(:portainer_url, &blank_to_nil/1)
    |> update_change(:logs_url, &blank_to_nil/1)
    |> validate_required([:name, :provider])
    |> validate_inclusion(:provider, @providers)
    |> validate_inclusion(:server_type, @server_types)
    |> validate_number(:ssh_port, greater_than: 0, less_than: 65_536)
    |> validate_length(:name, max: 120)
    |> validate_http_urls([:metrics_url, :status_url, :portainer_url, :logs_url])
    |> unique_constraint([:user_id, :name])
  end

  def ssh_command(%__MODULE__{} = host) do
    user = host.ssh_user || "ubuntu"
    port = host.ssh_port || 22
    target = host.ssh_host || host.hostname

    cond do
      is_nil(target) or target == "" ->
        nil

      port == 22 ->
        "ssh #{user}@#{target}"

      true ->
        "ssh -p #{port} #{user}@#{target}"
    end
  end

  defp validate_http_urls(changeset, fields) do
    Enum.reduce(fields, changeset, fn field, cs ->
      case get_field(cs, field) do
        nil ->
          cs

        url when is_binary(url) ->
          if String.match?(url, ~r/^https?:\/\/[^\s]+$/i) do
            cs
          else
            add_error(cs, field, "http veya https bağlantısı girin")
          end

        _ ->
          cs
      end
    end)
  end

  defp trim(nil), do: nil
  defp trim(v) when is_binary(v), do: String.trim(v)
  defp trim(v), do: v

  defp blank_to_nil(nil), do: nil

  defp blank_to_nil(v) when is_binary(v) do
    case String.trim(v) do
      "" -> nil
      t -> t
    end
  end

  defp blank_to_nil(v), do: v
end
