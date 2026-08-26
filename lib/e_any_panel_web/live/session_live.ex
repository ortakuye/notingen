defmodule EAnyPanelWeb.SessionLive do
  use EAnyPanelWeb, :live_view

  embed_templates "session_live/*"

  alias EAnyPanel.Accounts

  @impl true
  def mount(_params, _session, socket) do
    # A viewer-only scope is enough for the login screen.
    {:ok,
     assign(socket,
       current_scope: %{},
       error: nil,
       setup_needed?: Accounts.setup_needed?(),
       form: to_form(%{"email" => "", "password" => ""})
     )}
  end

  @impl true
  def handle_event("login", %{"user" => %{"email" => email, "password" => password}}, socket) do
    case Accounts.authenticate_by_email_and_password(email, password) do
      {:ok, user} ->
        # The actual session write happens in the controller (websockets cannot
        # mutate the Plug session). We hand the verified credentials to a
        # controller action via push_navigate + a signed token. See SessionController.
        token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", user.id)

        {:noreply,
         socket
         |> put_flash(:info, "Welcome back, #{user.email}")
         |> push_navigate(to: ~p"/session/create?token=#{token}")}

      :error ->
        form = to_form(%{"email" => email, "password" => ""})

        {:noreply, assign(socket, form: form, error: "Invalid email or password")}
    end
  end

  @impl true
  def handle_event("verify_totp", %{"code" => code}, socket) do
    user = socket.assigns[:current_user]

    case user do
      nil ->
        {:noreply, assign(socket, error: "User not authenticated, please login first")}

      user ->
        if Accounts.verify_totp(user.totp_secret, code) do
          {:noreply, assign(socket, totp_verified: true)}
        else
          {:noreply, assign(socket, error: "Invalid TOTP code")}
        end
    end
  end

  @impl true
  def handle_event("logout", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/logout")}
  end
end
