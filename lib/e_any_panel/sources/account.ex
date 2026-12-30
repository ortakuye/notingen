defmodule EAnyPanel.Sources.Account do
  use Ecto.Schema
  import Ecto.Changeset

  schema "source_accounts" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :kind, :string
    field :label, :string, default: ""
    field :feed_url, :string
    field :external_id, :string
    field :access_token, EAnyPanel.Vault.EncryptedString
    field :token_expires_at, :utc_datetime
    field :status, :string, default: "active"
    field :last_sync_at, :utc_datetime
    field :last_error, :string
    field :failure_count, :integer, default: 0
    field :backoff_until, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(account, attrs) do
    account
    |> cast(attrs, [
      :kind,
      :label,
      :feed_url,
      :external_id,
      :access_token,
      :token_expires_at,
      :status,
      :last_sync_at,
      :last_error,
      :failure_count,
      :backoff_until
    ])
    |> validate_required([:user_id, :kind, :status])
    |> validate_inclusion(:kind, ~w(youtube rss instagram link))
    |> validate_inclusion(:status, ~w(active disconnected))
    |> unique_constraint([:user_id, :kind, :external_id],
      name: :source_accounts_user_kind_external_index
    )
  end
end
