defmodule EAnyPanel.Infra.DnsRecord do
  use Ecto.Schema
  import Ecto.Changeset

  @types ~w(A AAAA CNAME MX TXT NS SRV CAA PTR SOA)

  schema "infra_dns_records" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :domain, EAnyPanel.Infra.Domain
    belongs_to :host, EAnyPanel.Infra.Host

    field :name, :string, default: "@"
    field :rtype, :string
    field :value, :string
    field :ttl, :integer
    field :priority, :integer
    field :proxied, :boolean, default: false
    field :source, :string, default: "manual"
    field :checked_at, :utc_datetime
    field :notes, :string

    timestamps(type: :utc_datetime)
  end

  def types, do: @types

  def changeset(record, attrs) do
    record
    |> cast(attrs, [
      :name,
      :rtype,
      :value,
      :ttl,
      :priority,
      :proxied,
      :source,
      :checked_at,
      :notes,
      :host_id
    ])
    |> update_change(:name, &trim_name/1)
    |> update_change(:rtype, &upcase/1)
    |> update_change(:value, &trim/1)
    |> validate_required([:name, :rtype, :value])
    |> validate_inclusion(:rtype, @types)
    |> validate_inclusion(:source, ~w(manual public))
  end

  defp trim_name(nil), do: "@"

  defp trim_name(v) when is_binary(v),
    do: v |> String.trim() |> then(&if(&1 == "", do: "@", else: &1))

  defp trim_name(v), do: v

  defp upcase(nil), do: nil
  defp upcase(v) when is_binary(v), do: v |> String.trim() |> String.upcase()
  defp upcase(v), do: v

  defp trim(nil), do: nil
  defp trim(v) when is_binary(v), do: String.trim(v)
  defp trim(v), do: v
end
