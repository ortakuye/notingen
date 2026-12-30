defmodule EAnyPanelWeb.SessionController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Accounts

  @doc """
  Receives the signed login token produced by `SessionLive` after a successful
  password check.

  Two-step flow:
    - `GET /session/create?token=X&step=totp` -> password was valid, TOTP still
      pending. We DO NOT write the session yet; instead we render the TOTP
      LiveView so the user can complete 2FA.
    - `GET /session/create?token=X` (no step) -> TOTP already verified (or the
      user has no TOTP secret). We write `user_id` into the Plug session and
      redirect to the dashboard.

  Websockets cannot mutate the Plug session, so this controller is the single
  place where the auth cookie is set.
  """
  def login(conn, params) do
    email = params["email"] || get_in(params, ["user", "email"]) || ""
    password = params["password"] || get_in(params, ["user", "password"]) || ""

    case Accounts.authenticate_by_email_and_password(email, password) do
      {:ok, user} ->
        token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", user.id)

        if user.totp_secret do
          redirect(conn, to: ~p"/session/create?token=#{token}&step=totp")
        else
          redirect(conn, to: ~p"/session/create?token=#{token}")
        end

      :error ->
        conn
        |> put_flash(:error, "E-posta veya şifre hatalı.")
        |> redirect(to: ~p"/login")
    end
  end

  def register(conn, params) do
    params = params["register"] || params

    user_attrs = %{
      "email" => params["email"],
      "password" => params["password"],
      "role" => "viewer"
    }

    tenant_attrs = %{
      "name" => params["name"] || params["slug"],
      "slug" => params["slug"],
      "url_mode" => params["url_mode"] || "subdomain",
      "custom_domain" => params["custom_domain"]
    }

    case Accounts.register_user(user_attrs, tenant_attrs) do
      {:ok, %{user: user}} ->
        token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", user.id)
        redirect(conn, to: ~p"/session/create?token=#{token}")

      {:error, _, _} ->
        conn
        |> put_flash(:error, "Kayıt başarısız.")
        |> redirect(to: ~p"/register")
    end
  end

  def totp(conn, %{"code" => code, "token" => token}) do
    case Phoenix.Token.verify(EAnyPanelWeb.Endpoint, "login", token, max_age: 120) do
      {:ok, user_id} ->
        user = Accounts.get_user(user_id)

        if user && Accounts.verify_totp(user.totp_secret, code) do
          redirect(conn, to: ~p"/session/create?token=#{token}")
        else
          conn
          |> put_flash(:error, "Kod hatalı.")
          |> redirect(to: ~p"/login/totp?token=#{token}")
        end

      {:error, _} ->
        conn
        |> put_flash(:error, "Oturum doldu.")
        |> redirect(to: ~p"/login")
    end
  end

  def totp(conn, _), do: redirect(conn, to: ~p"/login")

  def claim(conn, params) do
    params = params["claim"] || params
    user = conn.assigns.current_user

    case Accounts.claim_guest_user(user, params) do
      {:ok, claimed} ->
        token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", claimed.id)
        redirect(conn, to: ~p"/session/create?token=#{token}")

      {:error, _} ->
        conn
        |> put_flash(:error, "Hesap tamamlanamadı.")
        |> redirect(to: ~p"/admin/notingen/hesap")
    end
  end

  def create(conn, %{"token" => token} = params) do
    case Phoenix.Token.verify(EAnyPanelWeb.Endpoint, "login", token, max_age: 120) do
      {:ok, user_id} ->
        user = Accounts.get_user(user_id)

        cond do
          # TOTP pending: hand off to the second-factor LiveView without writing
          # the session yet (so 2FA cannot be skipped).
          params["step"] == "totp" ->
            conn
            |> redirect(to: ~p"/login/totp?token=#{token}")

          # User has no TOTP secret configured: single-factor is enough.
          is_nil(user) or is_nil(user.totp_secret) ->
            conn
            |> put_session(:user_id, user_id)
            |> redirect(to: ~p"/admin")

          # SECURITY: user HAS a TOTP secret but no step param means 2FA was
          # skipped. Reject and force the second factor.
          true ->
            conn
            |> put_flash(:error, "Two-factor authentication required.")
            |> redirect(to: ~p"/login/totp?token=#{token}")
        end

      {:error, _} ->
        conn
        |> put_flash(:error, "Session expired, please log in again.")
        |> redirect(to: ~p"/login")
    end
  end

  @doc """
  Clears the session (and any remember-me cookie) then redirects to login.

  Guests are first sent to claim/membership unless `force=1`.
  """
  def delete(conn, params) do
    user =
      case get_session(conn, :user_id) do
        id when is_integer(id) -> Accounts.get_user(id)
        _ -> nil
      end

    if Accounts.guest?(user) and params["force"] != "1" do
      redirect(conn, to: ~p"/admin/notingen/hesap?cikis=1")
    else
      conn
      |> configure_session(drop: true)
      |> clear_session()
      |> delete_resp_cookie("_e_any_panel_key", path: "/")
      |> delete_resp_cookie("remember_me", path: "/")
      |> redirect(to: ~p"/")
    end
  end

  @doc """
  Opens NOTINGEN immediately (silent guest session if needed).
  """
  def start_guest(conn, params) do
    dest = safe_next(params["next"])

    case get_session(conn, :user_id) do
      user_id when is_integer(user_id) ->
        case Accounts.get_user(user_id) do
          %{guest: true} ->
            redirect(conn, to: dest)

          %{} ->
            redirect(conn, to: dest)

          nil ->
            create_and_enter_guest(conn, dest)
        end

      _ ->
        create_and_enter_guest(conn, dest)
    end
  end

  defp create_and_enter_guest(conn, dest) do
    locale = get_session(conn, :locale) || "tr"

    case Accounts.create_guest_user(locale: locale) do
      {:ok, user} ->
        conn
        |> put_session(:user_id, user.id)
        |> redirect(to: dest)

      {:error, _} ->
        conn
        |> put_flash(:error, "Panele girilemedi. Tekrar dene.")
        |> redirect(to: ~p"/")
    end
  end

  defp safe_next(path) when is_binary(path) do
    if String.starts_with?(path, "/admin/notingen/") and not String.contains?(path, "://") do
      path
    else
      ~p"/admin/notingen"
    end
  end

  defp safe_next(_), do: ~p"/admin/notingen"
end
