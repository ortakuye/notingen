defmodule EAnyPanelWeb.SessionLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts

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

  def render(%{live_action: :new} = assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="mx-auto max-w-md">
        <h1 class="text-2xl font-semibold mb-6">Sign in to e-any panel</h1>

        <%= if @setup_needed? do %>
          <div class="alert alert-warning mb-4">
            <span>First-time setup: create an admin with</span>
            <code class="ml-2">mix e_any_panel.create_admin you@e-any.online password</code>
          </div>
        <% end %>

        <.form for={@form} id="login-form" phx-submit="login">
          <.input field={@form[:email]} type="email" label="Email" required />
          <.input field={@form[:password]} type="password" label="Password" required />
          <div class="mt-4">
            <button type="submit" class="btn btn-primary">Login</button>
          </div>
        </.form>

        <%= if @error do %>
          <p class="mt-2 text-error"><%= @error %></p>
        <% end %>
      </div>
    </Layouts.app>
    """
  end

  def render(%{live_action: :totp} = assigns) do
    form = to_form(%{"code" => ""})

    ~H"""
    <Layouts.app flash={@flash}>
      <div class="mx-auto max-w-md">
        <h1 class="text-2xl font-semibold mb-6">Two-factor verification</h1>
        <p>Enter the TOTP code from your authenticator app.</p>

        <.form for={form} id="totp-form" phx-submit="verify_totp">
          <.input field={form[:code]} type="text" label="TOTP Code" required />
          <div class="mt-4">
            <button type="submit" class="btn btn-primary">Verify</button>
          </div>
        </.form>

        <%= if @error do %>
          <p class="mt-2 text-error"><%= @error %></p>
        <% end %>
      </div>
    </Layouts.app>
    """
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
