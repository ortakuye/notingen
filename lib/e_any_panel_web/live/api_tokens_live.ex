defmodule EAnyPanelWeb.ApiTokensLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.ApiTokens
  alias EAnyPanel.ApiTokens.Token

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "API belirteçleri")
     |> assign(:form, to_form(Token.changeset(%Token{}, %{}), as: :token))
     |> assign(:fresh_token, nil)
     |> reload()}
  end

  def handle_event("save", %{"token" => attrs}, socket) do
    case ApiTokens.create(socket.assigns.current_user.id, attrs) do
      {:ok, _token, raw} ->
        {:noreply,
         socket
         |> assign(form: to_form(Token.changeset(%Token{}, %{}), as: :token), fresh_token: raw)
         |> reload()}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :token))}
    end
  end

  def handle_event("revoke", %{"id" => id}, socket) do
    ApiTokens.revoke(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  def handle_event("dismiss", _, socket) do
    {:noreply, assign(socket, :fresh_token, nil)}
  end

  defp reload(socket) do
    assign(socket, :tokens, ApiTokens.list(socket.assigns.current_user.id))
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="api-tokens" title="API belirteçleri">
      <p class="mb-4 text-sm opacity-70">
        Belirteç kullanıcıya aittir ve yalnızca özeti saklanır. İsteklerde
        <code>Authorization: Bearer eany_…</code>
        gönderin.
      </p>
      <div
        :if={@fresh_token}
        id="fresh-token"
        class="mb-4 rounded-xl border border-warning bg-base-100 p-4"
      >
        <p class="font-medium">Bu belirteç bir daha gösterilmez.</p>
        <input
          id="fresh-api-token"
          class="input input-bordered mt-2 w-full font-mono text-xs"
          readonly
          value={@fresh_token}
        />
        <button id="dismiss-token" class="btn btn-sm mt-3" type="button" phx-click="dismiss">
          Gizle
        </button>
      </div>
      <.form
        for={@form}
        id="api-token-form"
        phx-submit="save"
        class="mb-6 flex flex-wrap items-end gap-2"
      >
        <.input field={@form[:name]} label="Ad" placeholder="Asistan" required />
        <button class="btn btn-primary" type="submit">Oluştur</button>
      </.form>
      <ul id="api-tokens" class="grid gap-2">
        <li
          :for={token <- @tokens}
          id={"token-#{token.id}"}
          class="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-base-300 p-3"
        >
          <div>
            <p class="font-medium">{token.name}</p>
            <p class="font-mono text-xs opacity-70">{token.token_prefix}…</p>
            <p :if={token.revoked_at} class="text-xs text-error">İptal edildi</p>
          </div>
          <button
            :if={is_nil(token.revoked_at)}
            class="btn btn-xs"
            phx-click="revoke"
            phx-value-id={token.id}
          >
            İptal
          </button>
        </li>
      </ul>
    </.toolkit>
    """
  end
end
