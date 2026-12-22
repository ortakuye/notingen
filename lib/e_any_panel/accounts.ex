defmodule EAnyPanel.Accounts do
  @moduledoc """
  Account / authentication context.

  Public self-serve registration creates a viewer + primary tenant.
  First admin can still be created via `mix e_any_panel.create_admin`.
  """
  import Ecto.Query, warn: false
  alias EAnyPanel.Repo
  alias EAnyPanel.Accounts.{GuestNames, User, UserIdentity}
  alias EAnyPanel.Tenants

  def list_users, do: Repo.all(User)

  # Role / permissions

  @roles ~w(admin manager viewer)

  @all_tabs ~w(dashboard activity panel secrets users settings)

  def roles, do: @roles
  def all_tabs, do: @all_tabs

  @doc "Role'a göre erişilebilir sekmeler. admin her şeyi görür, diğerleri sadece allowed_tabs'takileri."
  def allowed_tabs_for(%User{} = user) do
    cond do
      guest?(user) ->
        []

      admin?(user) ->
        @all_tabs

      is_binary(user.allowed_tabs) and user.allowed_tabs != "" ->
        case Jason.decode(user.allowed_tabs) do
          {:ok, tabs} when is_list(tabs) -> tabs
          _ -> []
        end

      true ->
        []
    end
  end

  @doc "Kullanıcı belirli bir sekmeye erişebilir mi?"
  def can_access_tab?(%User{} = user, tab) do
    cond do
      guest?(user) -> false
      admin?(user) -> true
      tab == "dashboard" -> true
      true -> tab in allowed_tabs_for(user)
    end
  end

  @doc "True only for a registered (non-guest) admin."
  def admin?(%User{} = user), do: not guest?(user) and user.role == "admin"
  def admin?(_), do: false

  @doc "Personal NOTINGEN workspace: registered admin or try-before-register guest."
  def personal_workspace?(%User{} = user), do: guest?(user) or admin?(user)
  def personal_workspace?(_), do: false

  @doc "Update user role + allowed tabs (admin only). Guests cannot become admin."
  def update_user_roles(user, attrs) do
    attrs = stringify_keys(attrs)
    requested_role = Map.get(attrs, "role") || user.role

    cond do
      guest?(user) and requested_role == "admin" ->
        {:error, :guest_cannot_be_admin}

      guest?(user) ->
        {:error, :guest_cannot_change_role}

      true ->
        changeset =
          user
          |> Ecto.Changeset.cast(attrs, [:role, :allowed_tabs])
          |> Ecto.Changeset.validate_inclusion(:role, @roles)

        changeset =
          if Ecto.Changeset.get_field(changeset, :guest) == true and
               Ecto.Changeset.get_field(changeset, :role) == "admin" do
            Ecto.Changeset.add_error(changeset, :role, "misafir üye olmadan yönetici olamaz")
          else
            changeset
          end

        case changeset do
          %Ecto.Changeset{valid?: true} = cs -> Repo.update(cs)
          cs -> {:error, cs}
        end
    end
  end

  def get_user(id), do: Repo.get(User, id)

  @doc "Look up a user by email. Matching ignores case and surrounding whitespace."
  def get_user_by_email(email) when is_binary(email) do
    normalized = normalize_email(email)

    if normalized == "" do
      nil
    else
      Repo.one(from u in User, where: fragment("lower(?)", u.email) == ^normalized)
    end
  end

  def get_user_by_email(_), do: nil

  def get_user_by_email!(email) do
    case get_user_by_email(email) do
      nil -> raise Ecto.NoResultsError, queryable: User
      user -> user
    end
  end

  def normalize_email(email) when is_binary(email) do
    email |> String.trim() |> String.downcase()
  end

  def normalize_email(_), do: ""

  # iPhone / some keyboards can submit fullwidth digits or other compatibility
  # characters that look identical but fail Argon2. NFKC keeps the password
  # sequence while folding those forms back to ASCII where applicable.
  defp normalize_password(password) when is_binary(password) do
    case :unicode.characters_to_nfkc_binary(password) do
      normalized when is_binary(normalized) -> normalized
      _ -> password
    end
  end

  @doc "Bang variant of `create_user/1` for tests/setup scripts."
  def create_user!(attrs) do
    user =
      %User{}
      |> User.changeset(attrs)
      |> Repo.insert!()

    _ = Tenants.ensure_primary_tenant!(user)
    user
  end

  @doc "Set or rotate the user's TOTP secret (used by 2FA enrollment)."
  def update_user_totp_secret(user, secret) when is_binary(secret) do
    user
    |> User.changeset(%{totp_secret: secret})
    |> Repo.update()
  end

  @doc "Create an admin user. Password is hashed with Argon2."
  def create_user(attrs) do
    case %User{} |> User.changeset(attrs) |> Repo.insert() do
      {:ok, user} ->
        _ = Tenants.ensure_primary_tenant!(user)
        {:ok, user}

      other ->
        other
    end
  end

  @doc """
  Self-serve registration: creates a viewer user and primary tenant with
  chosen slug / url_mode / optional custom_domain.
  """
  def register_user(user_attrs, tenant_attrs \\ %{}) when is_map(user_attrs) do
    user_attrs =
      user_attrs
      |> stringify_keys()
      |> Map.put("role", Map.get(user_attrs, :role) || Map.get(user_attrs, "role") || "viewer")

    tenant_attrs = stringify_keys(tenant_attrs)

    Ecto.Multi.new()
    |> Ecto.Multi.insert(:user, User.changeset(%User{}, user_attrs))
    |> Ecto.Multi.run(:tenant, fn _repo, %{user: user} ->
      slug =
        case Map.get(tenant_attrs, "slug") do
          s when is_binary(s) ->
            trimmed = String.trim(s)
            if trimmed != "", do: trimmed, else: nil

          _ ->
            nil
        end

      Tenants.create_tenant(%{
        name: Map.get(tenant_attrs, "name") || default_tenant_name(user),
        slug: slug || default_tenant_slug(user),
        url_mode: Map.get(tenant_attrs, "url_mode", "subdomain"),
        custom_domain: Map.get(tenant_attrs, "custom_domain"),
        primary: true,
        owner_user_id: user.id
      })
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{user: user, tenant: tenant}} -> {:ok, %{user: user, tenant: tenant}}
      {:error, :user, changeset, _} -> {:error, :user, changeset}
      {:error, :tenant, changeset, _} -> {:error, :tenant, changeset}
    end
  end

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp default_tenant_name(%User{email: email}) when is_binary(email) do
    email
    |> String.split("@")
    |> List.first()
    |> to_string()
    |> String.replace(~r/[^a-zA-Z0-9]+/, " ")
    |> String.trim()
    |> case do
      "" -> "NOTINGEN"
      name -> String.slice(name, 0, 80)
    end
  end

  defp default_tenant_name(_), do: "NOTINGEN"

  defp default_tenant_slug(%User{email: email, id: id}) do
    base =
      email
      |> to_string()
      |> String.split("@")
      |> List.first()
      |> to_string()
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")
      |> case do
        "" -> "user-#{id}"
        slug -> String.slice(slug, 0, 40)
      end

    if Tenants.slug_available?(base), do: base, else: "#{base}-#{id}"
  end

  def guest?(%User{guest: true}), do: true
  def guest?(_), do: false

  @doc "Visible name for UI. Guests get a warm generated name, never a raw id."
  def display_label(user, locale \\ "tr")

  def display_label(%User{} = user, locale) do
    custom = user.display_name |> to_string() |> String.trim()

    cond do
      custom != "" and not GuestNames.robotic?(custom) ->
        custom

      guest?(user) ->
        GuestNames.for_user(user, locale)

      is_binary(user.username) and user.username != "" ->
        user.username

      is_binary(user.email) and user.email != "" ->
        user.email

      true ->
        "NOTINGEN"
    end
  end

  def display_label(_, _), do: "NOTINGEN"

  @doc "Create an ephemeral guest user for try-before-register."
  def create_guest_user(opts \\ []) do
    uuid = Ecto.UUID.generate()
    locale = Keyword.get(opts, :locale, "tr")
    email = "guest-#{uuid}@guest.notingen.local"

    attrs = %{
      email: email,
      hashed_password: Argon2.hash_pwd_salt(Ecto.UUID.generate()),
      guest: true,
      allowed_tabs: "[]",
      display_name: GuestNames.generate("guest:" <> uuid, locale)
    }

    case %User{} |> User.guest_changeset(attrs) |> Repo.insert() do
      {:ok, user} ->
        _ = Tenants.ensure_primary_tenant!(user)
        {:ok, user}

      other ->
        other
    end
  end

  @doc "Guest may override the generated display name."
  def update_guest_display_name(%User{} = user, name) do
    if guest?(user) do
      user
      |> User.display_name_changeset(%{display_name: name})
      |> Repo.update()
    else
      {:error, :not_guest}
    end
  end

  def update_guest_display_name(_, _), do: {:error, :not_guest}

  @doc "Claim a guest account with username, email, and password."
  def claim_guest_user(%User{guest: true} = user, attrs) when is_map(attrs) do
    attrs = stringify_keys(attrs)

    case user |> User.claim_changeset(attrs) |> Repo.update() do
      {:ok, claimed} = ok ->
        _ = maybe_rename_tenant(claimed)
        ok

      other ->
        other
    end
  end

  def claim_guest_user(_, _), do: {:error, :not_guest}

  defp maybe_rename_tenant(%User{} = user) do
    case Tenants.list_for_user(user) do
      [tenant | _] ->
        slug =
          if is_binary(user.username) and user.username != "" and
               Tenants.slug_available?(user.username, tenant.id) do
            user.username
          else
            tenant.slug
          end

        Tenants.update_tenant_domains(tenant, %{
          name: user.username || tenant.name,
          slug: slug
        })

      _ ->
        Tenants.ensure_primary_tenant!(user)
    end
  end

  @doc "Authenticate by email + password. Returns `{:ok, user}` or `:error`."
  def authenticate_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    password = normalize_password(password)

    with user when not is_nil(user) <- get_user_by_email(email),
         false <- guest?(user),
         true <- password_match?(user, password) do
      {:ok, user}
    else
      _ -> :error
    end
  end

  def authenticate_by_email_and_password(_, _), do: :error

  defp password_match?(%User{hashed_password: hash}, password)
       when is_binary(hash) and hash != "" do
    Argon2.verify_pass(password, hash)
  end

  defp password_match?(_, _), do: false

  @doc "Re-verify the password for an already-known user (vault re-auth)."
  def verify_password(user, password) when is_binary(password) do
    password = normalize_password(password)
    if password_match?(user, password), do: :ok, else: :error
  end

  @doc "Find a linked OAuth identity."
  def get_identity(provider, uid)
      when is_binary(provider) and is_binary(uid) do
    Repo.one(
      from i in UserIdentity,
        where: i.provider == ^provider and i.uid == ^uid,
        preload: [:user]
    )
  end

  @doc """
  Resolve an Assent user map into a local user.

  Links an existing identity, attaches to email match, claims a guest session,
  or creates a new viewer.
  """
  def upsert_from_oauth(provider, oauth_user, opts \\ [])
      when is_binary(provider) and is_map(oauth_user) do
    uid = oauth_uid(oauth_user)
    email = oauth_email(oauth_user)
    guest = Keyword.get(opts, :guest)

    cond do
      is_nil(uid) or uid == "" ->
        {:error, :missing_uid}

      is_nil(email) or email == "" ->
        {:error, :missing_email}

      true ->
        case do_upsert_from_oauth(provider, uid, email, oauth_user, guest) do
          {:ok, user} -> {:ok, user}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp do_upsert_from_oauth(provider, uid, email, oauth_user, guest) do
    Repo.transaction(fn ->
      case get_identity(provider, uid) do
        %UserIdentity{user: %User{} = user} ->
          discard_guest_if_other(guest, user)
          user

        nil ->
          user = resolve_oauth_user(email, oauth_user, guest)

          case link_identity(user, provider, uid) do
            {:ok, _} -> user
            {:error, changeset} -> Repo.rollback(changeset)
          end
      end
    end)
  end

  defp resolve_oauth_user(email, oauth_user, guest) do
    if guest?(guest) do
      claim_guest_via_oauth!(guest, email, oauth_user)
    else
      case get_user_by_email(email) do
        %User{} = user ->
          if guest?(user) do
            claim_guest_via_oauth!(user, email, oauth_user)
          else
            user
          end

        nil ->
          create_oauth_user!(email, oauth_user)
      end
    end
  end

  defp discard_guest_if_other(%User{} = guest, %User{} = user) do
    if guest?(guest) and guest.id != user.id do
      _ = Repo.delete(guest)
    end

    :ok
  end

  defp discard_guest_if_other(_, _), do: :ok

  defp claim_guest_via_oauth!(%User{} = guest, email, oauth_user) do
    username = oauth_username(oauth_user, email)

    attrs = %{
      "email" => email,
      "username" => username,
      "role" => "admin",
      "guest" => false,
      "display_name" => guest.display_name
    }

    case guest |> User.oauth_changeset(attrs) |> Repo.update() do
      {:ok, claimed} ->
        _ = maybe_rename_tenant(claimed)
        claimed

      {:error, changeset} ->
        Repo.rollback(changeset)
    end
  end

  defp create_oauth_user!(email, oauth_user) do
    attrs = %{
      "email" => email,
      "username" => oauth_username(oauth_user, email),
      "role" => "viewer",
      "guest" => false
    }

    case %User{} |> User.oauth_changeset(attrs) |> Repo.insert() do
      {:ok, user} ->
        _ = Tenants.ensure_primary_tenant!(user)
        user

      {:error, changeset} ->
        Repo.rollback(changeset)
    end
  end

  def link_identity(%User{} = user, provider, uid)
      when is_binary(provider) and is_binary(uid) do
    %UserIdentity{}
    |> UserIdentity.changeset(%{provider: provider, uid: uid, user_id: user.id})
    |> Repo.insert()
  end

  defp oauth_uid(%{"sub" => sub}) when is_binary(sub) and sub != "", do: sub
  defp oauth_uid(%{sub: sub}) when is_binary(sub) and sub != "", do: sub
  defp oauth_uid(%{"id" => id}) when is_binary(id) and id != "", do: id
  defp oauth_uid(%{id: id}) when is_binary(id) and id != "", do: to_string(id)
  defp oauth_uid(%{"id" => id}) when is_integer(id), do: Integer.to_string(id)
  defp oauth_uid(_), do: nil

  defp oauth_email(user) do
    raw =
      Map.get(user, "email") ||
        Map.get(user, :email) ||
        get_in(user, ["user", "email"])

    case normalize_email(raw) do
      "" -> nil
      email -> email
    end
  end

  defp oauth_username(oauth_user, email) do
    raw =
      Map.get(oauth_user, "preferred_username") ||
        Map.get(oauth_user, "nickname") ||
        Map.get(oauth_user, "name") ||
        email |> String.split("@") |> List.first()

    raw
    |> to_string()
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9_-]+/, "-")
    |> String.trim("-")
    |> case do
      s when byte_size(s) < 3 ->
        "user-#{System.unique_integer([:positive])}"

      s ->
        String.slice(s, 0, 32)
    end
    |> unique_username()
  end

  defp unique_username(base) do
    if Repo.exists?(from u in User, where: u.username == ^base) do
      unique_username("#{String.slice(base, 0, 24)}-#{System.unique_integer([:positive])}")
    else
      base
    end
  end

  @doc "Verify a TOTP code against the user's binary secret."
  def verify_totp(nil, _code), do: false

  def verify_totp(secret, code) when is_binary(secret) and is_binary(code) do
    NimbleTOTP.valid?(secret, code, interval: 30, grace: 1)
  end

  def totp_provisioning_uri(user, label \\ "NOTINGEN") do
    if user.totp_secret do
      NimbleTOTP.otpauth_uri("#{label}:#{user.email}", user.totp_secret)
    else
      nil
    end
  end

  @doc "Number of existing users (used to decide if setup is needed)."
  def user_count, do: Repo.aggregate(User, :count)

  def registered_user_count do
    Repo.aggregate(from(u in User, where: u.guest == false), :count)
  end

  def setup_needed?, do: registered_user_count() == 0
end
