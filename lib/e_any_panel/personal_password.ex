defmodule EAnyPanel.PersonalPassword do
  use Ecto.Schema
  import Ecto.Changeset

  schema "personal_passwords" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :title, :string
    field :username, EAnyPanel.Vault.EncryptedString
    field :password, EAnyPanel.Vault.EncryptedString
    field :url, :string

    timestamps(type: :utc_datetime)
  end

  def changeset(record, attrs) do
    record
    |> cast(attrs, [:title, :username, :password, :url])
    |> update_change(:title, &trim/1)
    |> update_change(:username, &trim/1)
    |> update_change(:url, &blank_to_nil/1)
    |> validate_required([:title, :password])
    |> validate_length(:title, max: 250)
    |> validate_length(:username, max: 250)
    |> validate_length(:password, max: 500)
    |> validate_format(:url, ~r/^https?:\/\/[^\s]+$/i,
      message: "http veya https bağlantısı girin"
    )
  end

  defp trim(nil), do: nil
  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(value), do: value

  defp blank_to_nil(nil), do: nil

  defp blank_to_nil(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp blank_to_nil(value), do: value
end
