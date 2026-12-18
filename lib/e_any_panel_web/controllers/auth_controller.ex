defmodule EAnyPanelWeb.AuthController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Accounts
  alias EAnyPanel.Auth.OAuth

  @doc "Start OAuth redirect for an enabled provider."
  def request(conn, %{"provider" => provider}) do
    provider = normalize_provider(provider)

    cond do
      provider in OAuth.coming_soon_providers() ->
        conn
        |> put_flash(:error, gettext("That sign-in option is coming soon."))
        |> redirect(to: ~p"/login")

      not OAuth.provider?(provider) ->
        conn
        |> put_flash(:error, gettext("Unknown sign-in provider."))
        |> redirect(to: ~p"/login")

      true ->
        case OAuth.authorize_url(provider) do
          {:ok, %{url: url, session_params: session_params}} ->
            conn
            |> put_session(:oauth_provider, provider)
            |> put_session(:oauth_session_params, session_params)
            |> redirect(external: url)

          {:error, :not_configured} ->
            conn
            |> put_flash(:error, gettext("That provider is not configured yet."))
            |> redirect(to: ~p"/login")

          {:error, _reason} ->
            conn
            |> put_flash(:error, gettext("Could not start sign-in."))
            |> redirect(to: ~p"/login")
        end
    end
  end

  @doc "OAuth callback — links or creates a user, then writes the session."
  def callback(conn, %{"provider" => provider} = params) do
    provider = normalize_provider(provider)
    session_params = get_session(conn, :oauth_session_params) || %{}
    guest = current_guest(conn)

    conn =
      conn
      |> delete_session(:oauth_session_params)
      |> delete_session(:oauth_provider)

    with true <- OAuth.provider?(provider),
         {:ok, %{user: oauth_user}} <- OAuth.callback(provider, params, session_params),
         {:ok, user} <- Accounts.upsert_from_oauth(provider, oauth_user, guest: guest) do
      finish_login(conn, user)
    else
      false ->
        conn
        |> put_flash(:error, gettext("Unknown sign-in provider."))
        |> redirect(to: ~p"/login")

      {:error, :not_configured} ->
        conn
        |> put_flash(:error, gettext("That provider is not configured yet."))
        |> redirect(to: ~p"/login")

      {:error, :missing_email} ->
        conn
        |> put_flash(:error, gettext("Your provider did not share an email address."))
        |> redirect(to: ~p"/login")

      {:error, _} ->
        conn
        |> put_flash(:error, gettext("Sign-in failed. Try again."))
        |> redirect(to: ~p"/login")
    end
  end

  defp finish_login(conn, user) do
    token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", user.id)

    if user.totp_secret do
      conn
      |> put_flash(:info, gettext("Enter the code from your authenticator app."))
      |> redirect(to: ~p"/session/create?token=#{token}&step=totp")
    else
      conn
      |> put_flash(:info, gettext("Welcome back"))
      |> redirect(to: ~p"/session/create?token=#{token}")
    end
  end

  defp current_guest(conn) do
    case get_session(conn, :user_id) do
      id when is_integer(id) ->
        user = Accounts.get_user(id)
        if Accounts.guest?(user), do: user

      _ ->
        nil
    end
  end

  defp normalize_provider(provider) when is_binary(provider) do
    provider |> String.trim() |> String.downcase()
  end

  defp normalize_provider(_), do: ""
end
