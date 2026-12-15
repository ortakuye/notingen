defmodule EAnyPanel.Notes.CalendarAccount do
  use Ecto.Schema
  import Ecto.Changeset

  schema "calendar_accounts" do
    belongs_to :user, EAnyPanel.Accounts.User

    field :provider, :string
    field :label, :string
    field :external_account_id, :string
    field :access_token, EAnyPanel.Vault.EncryptedString
    field :refresh_token, EAnyPanel.Vault.EncryptedString
    field :token_expires_at, :utc_datetime
    field :sync_mode, :string, default: "view"
    field :enabled, :boolean, default: true
    field :color, :string, default: "#0d9488"
    field :share_level, :string, default: "title_dates"
    field :date_kinds, {:array, :string}, default: ["due_at"]
    field :meta, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  def changeset(account, attrs) do
    account
    |> cast(attrs, [
      :provider,
      :label,
      :external_account_id,
      :access_token,
      :refresh_token,
      :token_expires_at,
      :sync_mode,
      :enabled,
      :color,
      :share_level,
      :date_kinds,
      :meta
    ])
    |> validate_required([:provider, :label, :sync_mode, :share_level])
    |> validate_inclusion(:provider, ~w(google outlook microsoft exchange caldav icssub local))
    |> validate_inclusion(:sync_mode, ~w(view import export bidirectional manual))
    |> validate_inclusion(:share_level, ~w(busy title title_dates title_link title_desc))
  end
end
