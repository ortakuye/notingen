defmodule EAnyPanel.MembershipQuotas.Window do
  use Ecto.Schema
  import Ecto.Changeset

  @providers ~w(cursor chatgpt antigravity)
  @kinds ~w(included credit)
  @sources ~w(none manual agy_cli)
  @units ~w(percent count tokens usd other)
  @timezones ~w(Europe/Istanbul UTC)

  schema "membership_quota_windows" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :provider, :string
    field :window_key, :string
    field :label, :string, default: ""
    field :kind, :string, default: "included"
    field :remaining_percent, :float
    field :remaining_amount, :string
    field :remaining_unit, :string
    field :resets_at, :utc_datetime
    field :timezone, :string, default: "Europe/Istanbul"
    field :value_source, :string, default: "none"
    field :notes, :string, default: ""
    field :last_value_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def providers, do: @providers
  def kinds, do: @kinds
  def sources, do: @sources
  def units, do: @units
  def timezones, do: @timezones

  def changeset(row, attrs) do
    row
    |> cast(attrs, [
      :provider,
      :window_key,
      :label,
      :kind,
      :remaining_percent,
      :remaining_amount,
      :remaining_unit,
      :resets_at,
      :timezone,
      :value_source,
      :notes,
      :last_value_at
    ])
    |> validate_required([:provider, :window_key, :label, :kind, :timezone, :value_source])
    |> validate_inclusion(:provider, @providers)
    |> validate_inclusion(:kind, @kinds)
    |> validate_inclusion(:value_source, @sources)
    |> validate_inclusion(:timezone, @timezones)
    |> validate_number(:remaining_percent,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 100.0
    )
    |> maybe_validate_unit()
    |> unique_constraint([:user_id, :provider, :window_key])
  end

  defp maybe_validate_unit(changeset) do
    case get_field(changeset, :remaining_unit) do
      nil -> changeset
      "" -> put_change(changeset, :remaining_unit, nil)
      _ -> validate_inclusion(changeset, :remaining_unit, @units)
    end
  end
end
