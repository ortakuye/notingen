defmodule EAnyPanelWeb.ClaimLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts

  def mount(params, _session, socket) do
    user = socket.assigns.current_user
    exit_flow? = params["cikis"] == "1" or params["exit"] == "1"

    cond do
      is_nil(user) ->
        {:ok, push_navigate(socket, to: ~p"/session/guest")}

      not Accounts.guest?(user) ->
        {:ok,
         socket
         |> put_flash(:info, gettext("Your account is already saved."))
         |> push_navigate(to: ~p"/admin/notingen")}

      true ->
        form =
          to_form(
            %{"username" => "", "email" => "", "password" => ""},
            as: :claim
          )

        {:ok,
         assign(socket,
           current_scope: %{user: user},
           page_title: gettext("Join"),
           exit_flow?: exit_flow?,
           form: form
         )}
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="claim"
      title={@page_title}
      locale={@locale}
      show_fab={false}
    >
      <section id="claim-account" class="mx-auto max-w-md grid gap-4">
        <p class="text-sm opacity-80">
          <%= if @exit_flow? do %>
            {gettext("Join before you leave — keep your notes and links.")}
          <% else %>
            {gettext("Join to keep your notes and links permanently.")}
          <% end %>
        </p>

        <.form
          for={@form}
          id="claim-form"
          action={~p"/admin/notingen/hesap"}
          method="post"
          phx-submit="claim"
          class="grid gap-3 rounded-2xl border border-base-300 bg-base-100 p-4"
        >
          <.input
            field={@form[:username]}
            type="text"
            label={gettext("Username")}
            autocomplete="username"
            required
            phx-debounce="blur"
          />
          <.input
            field={@form[:email]}
            type="email"
            label={gettext("Email")}
            autocomplete="email"
            required
            phx-debounce="blur"
          />
          <.input
            field={@form[:password]}
            type="password"
            label={gettext("Password")}
            autocomplete="new-password"
            required
          />
          <button id="claim-submit" type="submit" class="btn btn-primary min-h-11 w-full">
            {gettext("Join")}
          </button>
        </.form>

        <%= if @exit_flow? do %>
          <form id="claim-skip-logout" action={~p"/logout?force=1"} method="post" class="block">
            <input type="hidden" name="_method" value="delete" />
            <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
            <button type="submit" class="btn btn-ghost min-h-11 w-full">
              {gettext("Leave without joining")}
            </button>
          </form>
        <% else %>
          <.link navigate={~p"/admin/notingen"} class="btn btn-ghost min-h-11">
            {gettext("Back to panel")}
          </.link>
        <% end %>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  def handle_event("claim", %{"claim" => params}, socket) do
    user = socket.assigns.current_user

    case Accounts.claim_guest_user(user, params) do
      {:ok, claimed} ->
        token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", claimed.id)

        {:noreply,
         socket
         |> put_flash(:info, gettext("Welcome, %{name}.", name: claimed.username))
         |> redirect(to: ~p"/session/create?token=#{token}")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :claim))}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, gettext("Could not finish registration."))}
    end
  end
end
