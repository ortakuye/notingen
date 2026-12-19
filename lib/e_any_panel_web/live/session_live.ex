defmodule EAnyPanelWeb.SessionLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.Auth.OAuth

  @impl true
  def mount(_params, session, socket) do
    # A viewer-only scope is enough for the login screen.
    socket =
      socket
      |> assign(:current_scope, %{})
      |> assign(:error, nil)
      |> assign(:setup_needed?, Accounts.setup_needed?())
      |> assign(:form, to_form(%{"email" => "", "password" => ""}))
      |> assign(:token, nil)
      |> assign(:oauth_enabled, OAuth.enabled_providers())
      |> assign(:oauth_coming_soon, OAuth.coming_soon_providers())

    # The TOTP step arrives via /login/totp?token=X — keep the token so the
    # verify handler can finalize the session.
    case session do
      %{"token" => token} -> {:ok, assign(socket, :token, token)}
      _ -> {:ok, socket}
    end
  end

  @impl true
  def render(%{live_action: :new} = assigns) do
    ~H"""
    <Layouts.app flash={@flash} hub={true}>
      <div class="mx-auto flex min-h-[100dvh] max-w-md flex-col justify-center px-4 py-8">
        <div class="mb-3 flex items-center justify-between gap-2">
          <p class="text-sm font-semibold tracking-[0.08em] text-primary">NOTINGEN</p>
          <EAnyPanelWeb.LocaleSwitcher.switcher
            locale={@locale || "en"}
            to={~p"/login"}
            id="login-locale"
          />
        </div>
        <.chip id="login-slogan-matters" name="matters" compact class="mt-1 text-base" />
        <h1 class="mt-2 text-2xl font-bold">{gettext("Sign in")}</h1>
        <p class="mt-1 text-sm opacity-70">{gettext("Connect to your panel.")}</p>

        <%= if @setup_needed? do %>
          <div class="alert alert-warning mt-4">
            <span>{gettext("First setup: create an admin.")}</span>
          </div>
        <% end %>

        <div id="oauth-providers" class="mt-6 grid gap-2">
          <a
            :for={provider <- @oauth_enabled}
            id={"oauth-" <> provider}
            href={~p"/auth/#{provider}"}
            class="btn btn-outline min-h-11 w-full justify-center"
          >
            {gettext("Continue with %{provider}", provider: OAuth.label(provider))}
          </a>
          <button
            :for={provider <- @oauth_coming_soon}
            id={"oauth-soon-" <> provider}
            type="button"
            class="btn btn-ghost min-h-11 w-full justify-center opacity-60"
            disabled
            title={gettext("Coming soon")}
          >
            {gettext("%{provider} — coming soon", provider: OAuth.label(provider))}
          </button>
        </div>

        <div class="divider text-xs opacity-60">{gettext("or email")}</div>

        <.form for={@form} id="login-form" phx-submit="login" class="grid gap-3">
          <.input
            field={@form[:email]}
            type="email"
            label={gettext("Email")}
            required
            autocomplete="username"
            autocapitalize="off"
            autocorrect="off"
            spellcheck="false"
            inputmode="email"
            class="input input-bordered w-full min-h-11"
          />
          <.input
            field={@form[:password]}
            type="password"
            label={gettext("Password")}
            required
            autocomplete="current-password"
            class="input input-bordered w-full min-h-11"
          />
          <button type="submit" id="login-submit" class="btn btn-primary min-h-11 w-full">
            {gettext("Sign in")}
          </button>
        </.form>

        <%= if @error do %>
          <p id="login-error" class="mt-3 text-error">{@error}</p>
        <% end %>

        <p class="mt-6 text-center text-sm opacity-70">
          {gettext("No account?")}
          <.link navigate={~p"/register"} id="login-to-register" class="link link-primary">
            {gettext("Register")}
          </.link>
        </p>
        <p class="mt-3 text-center text-sm">
          <.link navigate={~p"/session/guest"} class="link">{gettext("Enter panel")}</.link>
        </p>
      </div>
    </Layouts.app>
    """
  end

  def render(%{live_action: :totp} = assigns) do
    assigns = assign(assigns, :totp_form, to_form(%{"code" => ""}))

    ~H"""
    <Layouts.app flash={@flash} hub={true}>
      <div class="mx-auto flex min-h-[100dvh] max-w-md flex-col justify-center px-4 py-8">
        <h1 class="text-2xl font-bold">{gettext("Verification")}</h1>
        <p class="mt-1 text-sm opacity-70">
          {gettext("Enter the code from your authenticator app.")}
        </p>

        <.form for={@totp_form} id="totp-form" phx-submit="verify_totp" class="mt-6 grid gap-3">
          <.input
            field={@totp_form[:code]}
            type="text"
            label={gettext("Code")}
            required
            inputmode="numeric"
            class="input input-bordered w-full min-h-11"
          />
          <input type="hidden" name="token" value={@token} />
          <button type="submit" class="btn btn-primary min-h-11 w-full">{gettext("Verify")}</button>
        </.form>

        <%= if @error do %>
          <p class="mt-3 text-error">{@error}</p>
        <% end %>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("login", %{"email" => email, "password" => password}, socket) do
    require Logger

    normalized_email = Accounts.normalize_email(email)

    Logger.warning(
      "LOGIN_ATTEMPT email=#{inspect(normalized_email)} pw_len=#{String.length(password)}"
    )

    case Accounts.authenticate_by_email_and_password(email, password) do
      {:ok, user} ->
        Logger.warning("LOGIN_OK user_id=#{user.id}")
        # Password valid. If the user has a TOTP secret we must complete 2FA
        # before writing the session; otherwise single-factor is enough.
        token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", user.id)

        {:noreply,
         if user.totp_secret do
           # Hand off to the TOTP LiveView (controller keeps session unwritten).
           socket
           |> put_flash(:info, gettext("Password accepted. Enter your 2FA code."))
           |> push_navigate(to: ~p"/session/create?token=#{token}&step=totp")
         else
           # No 2FA configured: finalize directly.
           socket
           |> put_flash(:info, gettext("Welcome back"))
           |> push_navigate(to: ~p"/session/create?token=#{token}")
         end}

      :error ->
        reason =
          if Accounts.get_user_by_email(email), do: "bad_password", else: "unknown_email"

        Logger.warning(
          "LOGIN_FAIL email=#{inspect(normalized_email)} reason=#{reason} pw_len=#{String.length(password)}"
        )

        form = to_form(%{"email" => email, "password" => ""})

        {:noreply, assign(socket, form: form, error: gettext("Invalid email or password."))}
    end
  end

  @impl true
  def handle_event("verify_totp", %{"code" => code, "token" => token}, socket) do
    case Phoenix.Token.verify(EAnyPanelWeb.Endpoint, "login", token, max_age: 120) do
      {:ok, user_id} ->
        user = Accounts.get_user(user_id)

        if user && Accounts.verify_totp(user.totp_secret, code) do
          # 2FA verified: finalize the session.
          {:noreply,
           socket
           |> put_flash(:info, gettext("Welcome back"))
           |> push_navigate(to: ~p"/session/create?token=#{token}")}
        else
          {:noreply, assign(socket, error: gettext("Invalid verification code."))}
        end

      {:error, _} ->
        {:noreply,
         socket
         |> put_flash(:error, gettext("Session expired, please sign in again."))
         |> push_navigate(to: ~p"/login")}
    end
  end

  @impl true
  def handle_event("logout", _params, socket) do
    # Cookie clear requires controller DELETE/POST + CSRF (see MobileShell.logout_button/1).
    {:noreply, redirect(socket, to: ~p"/login")}
  end
end
