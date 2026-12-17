defmodule EAnyPanel.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  schema "users" do
    field :email, :string
    field :hashed_password, :string
    field :totp_secret, :string
    field :role, :string, default: "viewer"
    field :allowed_tabs, :string, default: "[]"

    field :password, :string, virtual: true

    timestamps()
  end

  @doc false
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :password, :totp_secret, :role, :allowed_tabs])
    |> update_change(:email, &normalize_email/1)
    |> update_change(:password, &normalize_password/1)
    |> validate_required([:email, :password])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "geçerli bir e-posta girin")
    |> validate_inclusion(:role, ~w(admin manager viewer))
    |> unique_constraint(:email)
    |> put_password_hash()
  end

  defp put_password_hash(%Ecto.Changeset{valid?: true, changes: %{password: pw}} = changeset) do
    put_change(changeset, :hashed_password, Argon2.hash_pwd_salt(pw))
  end

  defp put_password_hash(changeset), do: changeset

  defp normalize_email(nil), do: nil

  defp normalize_email(email) when is_binary(email) do
    email |> String.trim() |> String.downcase()
  end

  defp normalize_email(email), do: email

  defp normalize_password(nil), do: nil

  defp normalize_password(password) when is_binary(password) do
    case :unicode.characters_to_nfkc_binary(password) do
      normalized when is_binary(normalized) -> normalized
      _ -> password
    end
  end

  defp normalize_password(password), do: password
end
