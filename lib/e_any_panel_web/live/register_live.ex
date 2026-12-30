defmodule EAnyPanelWeb.RegisterLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.Tenants

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:current_scope, %{})
     |> assign(:page_title, "Kayıt")
     |> assign(:error, nil)
     |> assign(:preview_url, Tenants.preview_public_url("xxxx", "subdomain"))
     |> assign(
       :form,
       to_form(
         %{
           "email" => "",
           "password" => "",
           "name" => "",
           "slug" => "",
           "url_mode" => "subdomain",
           "custom_domain" => ""
         },
         as: :register
       )
     )}
  end

  @impl true
  def handle_event("validate", %{"register" => params}, socket) do
    preview =
      Tenants.preview_public_url(
        params["slug"],
        params["url_mode"],
        params["custom_domain"]
      )

    {:noreply,
     socket
     |> assign(:preview_url, preview)
     |> assign(:form, to_form(params, as: :register))
     |> assign(:error, nil)}
  end

  def handle_event("register", %{"register" => params}, socket) do
    user_attrs = %{
      "email" => params["email"],
      "password" => params["password"],
      "role" => "viewer"
    }

    tenant_attrs = %{
      "name" => blank_to_nil(params["name"]) || params["slug"],
      "slug" => params["slug"],
      "url_mode" => params["url_mode"] || "subdomain",
      "custom_domain" => blank_to_nil(params["custom_domain"])
    }

    case Accounts.register_user(user_attrs, tenant_attrs) do
      {:ok, %{user: user}} ->
        token = Phoenix.Token.sign(EAnyPanelWeb.Endpoint, "login", user.id)
        {:noreply, push_navigate(socket, to: ~p"/session/create?token=#{token}")}

      {:error, :user, changeset} ->
        {:noreply,
         socket
         |> assign(:form, to_form(params, as: :register))
         |> assign(:error, first_error(changeset) || "Kayıt başarısız.")}

      {:error, :tenant, changeset} ->
        {:noreply,
         socket
         |> assign(:form, to_form(params, as: :register))
         |> assign(:error, first_error(changeset) || "Domain ayarı geçersiz.")}
    end
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v) when is_binary(v), do: if(String.trim(v) == "", do: nil, else: v)

  defp first_error(%Ecto.Changeset{} = cs) do
    case Ecto.Changeset.traverse_errors(cs, fn {msg, opts} ->
           Enum.reduce(opts, msg, fn {key, value}, acc ->
             String.replace(acc, "%{#{key}}", to_string(value))
           end)
         end) do
      errors when map_size(errors) > 0 ->
        {field, [msg | _]} = Enum.at(Map.to_list(errors), 0)
        "#{field}: #{msg}"

      _ ->
        nil
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} hub={true}>
      <div class="mx-auto flex min-h-[100dvh] max-w-lg flex-col justify-center px-4 py-8">
        <p class="text-sm font-semibold tracking-[0.08em] text-primary">NOTINGEN</p>
        <h1 class="mt-2 text-2xl font-bold">Kayıt ol</h1>
        <p class="mt-1 text-sm opacity-70">
          Hesabını oluştur; kişisel adresini şimdi seç veya sonra Profil’den değiştir.
        </p>

        <.form
          for={@form}
          id="register-form"
          action={~p"/register"}
          method="post"
          phx-change="validate"
          phx-submit="register"
          class="mt-6 grid gap-3"
        >
          <.input
            field={@form[:email]}
            type="email"
            label="E-posta"
            required
            autocomplete="username"
            class="input input-bordered w-full min-h-11"
          />
          <.input
            field={@form[:password]}
            type="password"
            label="Şifre"
            required
            autocomplete="new-password"
            class="input input-bordered w-full min-h-11"
          />
          <.input
            field={@form[:name]}
            type="text"
            label="Workspace adı"
            placeholder="Köksan"
            class="input input-bordered w-full min-h-11"
          />
          <.input
            field={@form[:slug]}
            type="text"
            label="Kısa ad (slug)"
            placeholder="koksan"
            required
            class="input input-bordered w-full min-h-11"
          />

          <fieldset id="register-url-mode" class="rounded-xl border border-base-300 p-3">
            <legend class="px-1 text-sm font-medium">Adres biçimi</legend>
            <div class="mt-2 grid gap-2">
              <label class="flex cursor-pointer items-start gap-2 rounded-lg border border-base-300 p-3 has-[:checked]:border-primary">
                <input
                  type="radio"
                  name={@form[:url_mode].name}
                  value="subdomain"
                  checked={@form[:url_mode].value in [nil, "", "subdomain"]}
                  class="radio radio-primary mt-1"
                />
                <span>
                  <span class="font-medium">Alt alan</span>
                  <span class="block text-xs opacity-60">xxxx.notingen.com</span>
                </span>
              </label>
              <label class="flex cursor-pointer items-start gap-2 rounded-lg border border-base-300 p-3 has-[:checked]:border-primary">
                <input
                  type="radio"
                  name={@form[:url_mode].name}
                  value="path"
                  checked={@form[:url_mode].value == "path"}
                  class="radio radio-primary mt-1"
                />
                <span>
                  <span class="font-medium">Yol</span>
                  <span class="block text-xs opacity-60">notingen.com/xxxx</span>
                </span>
              </label>
              <label class="flex cursor-pointer items-start gap-2 rounded-lg border border-base-300 p-3 has-[:checked]:border-primary">
                <input
                  type="radio"
                  name={@form[:url_mode].name}
                  value="custom"
                  checked={@form[:url_mode].value == "custom"}
                  class="radio radio-primary mt-1"
                />
                <span>
                  <span class="font-medium">Kendi domainim</span>
                  <span class="block text-xs opacity-60">ör. notes.ornek.com</span>
                </span>
              </label>
            </div>
          </fieldset>

          <.input
            :if={@form[:url_mode].value == "custom"}
            field={@form[:custom_domain]}
            type="text"
            label="Özel domain"
            placeholder="notes.ornek.com"
            class="input input-bordered w-full min-h-11"
          />

          <p id="register-preview" class="rounded-lg bg-base-200 px-3 py-2 text-sm">
            Adresin: <span class="font-medium">{@preview_url}</span>
          </p>

          <button type="submit" id="register-submit" class="btn btn-primary min-h-11 w-full">
            Hesap oluştur
          </button>
        </.form>

        <%= if @error do %>
          <p id="register-error" class="mt-3 text-error">{@error}</p>
        <% end %>

        <p class="mt-6 text-center text-sm opacity-70">
          Zaten hesabın var mı?
          <.link navigate={~p"/login"} class="link link-primary">Giriş yap</.link>
        </p>
      </div>
    </Layouts.app>
    """
  end
end
