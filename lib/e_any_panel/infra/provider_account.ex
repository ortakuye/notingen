defmodule EAnyPanel.Infra.ProviderAccount do
  use Ecto.Schema
  import Ecto.Changeset

  @kinds ~w(registrar dns hosting email cloud other)
  @two_factor ~w(unknown off on)

  schema "infra_provider_accounts" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :personal_password, EAnyPanel.PersonalPassword

    field :company, :string
    field :service_kind, :string, default: "registrar"
    field :website, :string
    field :panel_url, :string
    field :username, :string
    field :login_email, :string
    field :notify_email, :string
    field :customer_no, :string
    field :two_factor, :string, default: "unknown"
    field :recovery_email, :string
    field :support_url, :string
    field :billing_note, :string
    field :verified_on, :date
    field :notes, :string

    has_many :domains, EAnyPanel.Infra.Domain

    timestamps(type: :utc_datetime)
  end

  def kinds, do: @kinds

  def changeset(account, attrs) do
    account
    |> cast(attrs, [
      :company,
      :service_kind,
      :website,
      :panel_url,
      :username,
      :login_email,
      :notify_email,
      :customer_no,
      :personal_password_id,
      :two_factor,
      :recovery_email,
      :support_url,
      :billing_note,
      :verified_on,
      :notes
    ])
    |> update_change(:company, &trim/1)
    |> update_change(:login_email, &blank_to_nil/1)
    |> update_change(:notify_email, &blank_to_nil/1)
    |> validate_required([:company, :service_kind])
    |> validate_inclusion(:service_kind, @kinds)
    |> validate_inclusion(:two_factor, @two_factor)
    |> validate_length(:company, max: 120)
    |> unique_constraint([:user_id, :company, :login_email],
      name: :infra_provider_accounts_owner_login_index
    )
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
