defmodule EAnyPanel.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  schema "users" do
    field :email, :string
    field :username, :string
    field :hashed_password, :string
    field :totp_secret, :string
    field :role, :string, default: "viewer"
    field :allowed_tabs, :string, default: "[]"
    field :guest, :boolean, default: false
    field :display_name, :string

    field :password, :string, virtual: true

    has_many :identities, EAnyPanel.Accounts.UserIdentity

    timestamps()
  end

  @doc false
  def changeset(user, attrs) do
    user
    |> cast(attrs, [
      :email,
      :username,
      :password,
      :totp_secret,
      :role,
      :allowed_tabs,
      :guest,
      :display_name
    ])
    |> update_change(:email, &normalize_email/1)
    |> update_change(:username, &normalize_username/1)
    |> update_change(:password, &normalize_password/1)
    |> update_change(:display_name, &normalize_display_name/1)
    |> validate_required([:email, :password])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "geçerli bir e-posta girin")
    |> validate_username()
    |> validate_inclusion(:role, ~w(admin manager viewer))
    |> validate_display_name()
    |> reject_guest_admin()
    |> unique_constraint(:email)
    |> unique_constraint(:username)
    |> put_password_hash()
  end

  @doc "Ephemeral try-before-register user (no real email/password yet)."
  def guest_changeset(user, attrs \\ %{}) do
    user
    |> cast(attrs, [:email, :hashed_password, :allowed_tabs, :display_name])
    |> update_change(:display_name, &normalize_display_name/1)
    |> validate_required([:email, :hashed_password])
    |> put_change(:guest, true)
    |> put_change(:role, "viewer")
    |> validate_display_name()
    |> reject_guest_admin()
    |> unique_constraint(:email)
  end

  @doc "OAuth-only account (no local password required)."
  def oauth_changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :username, :role, :allowed_tabs, :display_name])
    |> update_change(:email, &normalize_email/1)
    |> update_change(:username, &normalize_username/1)
    |> update_change(:display_name, &normalize_display_name/1)
    |> validate_required([:email])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "enter a valid email")
    |> validate_username_optional()
    |> validate_inclusion(:role, ~w(admin manager viewer))
    |> validate_display_name()
    |> put_change(:guest, false)
    |> unique_constraint(:email)
    |> unique_constraint(:username)
  end

  @doc "Convert a guest into a durable account (username + email + password)."
  def claim_changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :username, :password])
    |> update_change(:email, &normalize_email/1)
    |> update_change(:username, &normalize_username/1)
    |> update_change(:password, &normalize_password/1)
    |> validate_required([:email, :username, :password])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "geçerli bir e-posta girin")
    |> validate_length(:password, min: 8, message: "en az 8 karakter")
    |> validate_username()
    |> validate_change(:email, fn :email, email ->
      if String.ends_with?(email, "@guest.notingen.local") do
        [email: "gerçek bir e-posta girin"]
      else
        []
      end
    end)
    |> put_change(:guest, false)
    |> put_change(:role, "viewer")
    |> unique_constraint(:email)
    |> unique_constraint(:username)
    |> put_password_hash()
  end

  @doc "Guest may choose a friendly display name."
  def display_name_changeset(user, attrs) do
    user
    |> cast(attrs, [:display_name])
    |> update_change(:display_name, &normalize_display_name/1)
    |> validate_required([:display_name])
    |> validate_display_name()
  end

  defp validate_username(changeset) do
    changeset
    |> validate_length(:username, min: 3, max: 32)
    |> validate_format(:username, ~r/^[a-z0-9][a-z0-9_-]*$/,
      message: "küçük harf, rakam, _ veya - (3–32)"
    )
  end

  defp validate_username_optional(changeset) do
    case get_field(changeset, :username) do
      nil -> changeset
      "" -> put_change(changeset, :username, nil)
      _ -> validate_username(changeset)
    end
  end

  defp reject_guest_admin(changeset) do
    guest? = get_field(changeset, :guest) == true
    role = get_field(changeset, :role)

    if guest? and role == "admin" do
      add_error(changeset, :role, "misafir üye olmadan yönetici olamaz")
    else
      changeset
    end
  end

  defp validate_display_name(changeset) do
    changeset
    |> validate_length(:display_name, min: 2, max: 40)
    |> validate_format(:display_name, ~r/^[\p{L}\p{N}][\p{L}\p{N} .'\-]*$/u,
      message: "harf ile başlayan sade bir ad girin"
    )
  end

  defp normalize_display_name(nil), do: nil

  defp normalize_display_name(name) when is_binary(name) do
    name |> String.trim() |> String.replace(~r/\s+/u, " ")
  end

  defp normalize_display_name(name), do: name

  defp normalize_username(nil), do: nil

  defp normalize_username(username) when is_binary(username) do
    username |> String.trim() |> String.downcase()
  end

  defp normalize_username(username), do: username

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
