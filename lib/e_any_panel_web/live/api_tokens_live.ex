defmodule EAnyPanelWeb.ApiTokensLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.ApiTokens
  alias EAnyPanel.ApiTokens.Token

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "API anahtarları")
     |> assign(
       :form,
       to_form(Token.changeset(%Token{}, %{"scopes_text" => "vault,cards"}), as: :token)
     )
     |> assign(:fresh_token, nil)
     |> reload()}
  end

  def handle_event("save", %{"token" => attrs}, socket) do
    attrs =
      Map.put_new(attrs, "scopes_text", Map.get(attrs, "scopes") || "vault,cards")

    case ApiTokens.create(socket.assigns.current_user.id, attrs) do
      {:ok, _token, raw} ->
        {:noreply,
         socket
         |> assign(
           form:
             to_form(Token.changeset(%Token{}, %{"scopes_text" => "vault,cards"}), as: :token),
           fresh_token: raw
         )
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

  defp scopes_display(nil), do: "vault,cards"
  defp scopes_display(""), do: "vault,cards"
  defp scopes_display([]), do: "vault,cards"
  defp scopes_display(list) when is_list(list), do: Enum.join(list, ",")
  defp scopes_display(other), do: to_string(other)

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="api-tokens" title="API anahtarları">
      <p class="mb-4 text-sm opacity-70">
        Anahtar ajan kimliğidir; yalnızca özeti saklanır. <code>Authorization: Bearer eany_…</code>
        · AI kasa için kapsamda <code>vault</code>
        olmalı ( <code>vault_request</code>
        ). Boş kapsam = tüm araçlar (önerilmez).
        Bot, MCP ve CLI kurulumu:
        <.link class="link" navigate={~p"/admin/notingen/botlar"}>Botlar</.link>
      </p>
      <div
        :if={@fresh_token}
        id="fresh-token"
        class="mb-4 rounded-xl border border-warning bg-base-100 p-4"
      >
        <p class="font-medium">Bu anahtar bir daha gösterilmez.</p>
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
        action={~p"/admin/api-tokens"}
        method="post"
        phx-submit="save"
        class="mb-6 flex flex-wrap items-end gap-2"
      >
        <.input field={@form[:name]} label="Ad" placeholder="claude-agent" required />
        <div class="form-control">
          <label class="label" for="token_scopes"><span class="label-text">Kapsam</span></label>
          <input
            id="token_scopes"
            type="text"
            name="token[scopes_text]"
            value={scopes_display(@form[:scopes_text].value || @form[:scopes].value)}
            placeholder="vault,cards"
            class="input input-bordered min-h-11"
          />
        </div>
        <button class="btn btn-primary min-h-11" type="submit">Oluştur</button>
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
            <p class="text-xs opacity-70">
              kapsam: {if token.scopes in [nil, []], do: "tümü", else: Enum.join(token.scopes, ", ")}
            </p>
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
