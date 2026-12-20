defmodule EAnyPanel.LiveTriggers.Trigger do
  use Ecto.Schema
  import Ecto.Changeset

  @kinds ~w(date_before price_threshold recurring)

  schema "live_triggers" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :page, EAnyPanel.HubEntry, foreign_key: :page_id
    field :kind, :string
    field :config, :map, default: %{}
    field :enabled, :boolean, default: true
    field :last_fired_at, :utc_datetime
    field :next_fire_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def kinds, do: @kinds

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:page_id, :kind, :config, :enabled, :last_fired_at, :next_fire_at])
    |> validate_required([:page_id, :kind])
    |> validate_inclusion(:kind, @kinds)
  end
end
