defmodule EAnyPanelWeb.GuestApprovalLive do
  @moduledoc "Public guest approval page. No account required. Secrets stay masked."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts.GuestNames
  alias EAnyPanel.GuestApprovals

  def mount(%{"token" => token}, _session, socket) do
    locale = socket.assigns[:locale] || "tr"
    friendly = GuestNames.for_token(token, locale)

    case GuestApprovals.fetch_public(token) do
      {:ok, view} ->
        {:ok,
         socket
         |> assign(
           page_title: view.title,
           token: token,
           view: view,
           error: nil,
           signed: view.status == "signed",
           friendly_name: friendly,
           form:
             to_form(
               %{"signer_name" => friendly, "pin" => "", "method" => view.signature_tier},
               as: :guest
             )
         )
         |> allow_upload(:document,
           accept: :any,
           max_entries: 1,
           max_file_size: 2_000_000
         )}

      {:error, _} ->
        {:ok,
         assign(socket,
           page_title: "Link geçersiz",
           token: token,
           view: nil,
           error: "Bu onay linki geçersiz veya süresi dolmuş.",
           signed: false,
           friendly_name: friendly,
           form: to_form(%{}, as: :guest)
         )}
    end
  end

  def handle_event("sign_pin", %{"guest" => params}, socket) do
    do_sign(socket, Map.put(params, "method", "pin"))
  end

  def handle_event("sign_wet", %{"guest" => params}, socket) do
    do_sign(socket, Map.put(params, "method", "wet"))
  end

  def handle_event("sign_upload", %{"guest" => params}, socket) do
    uploaded =
      consume_uploaded_entries(socket, :document, fn %{path: path}, entry ->
        {:ok, %{bytes: File.read!(path), filename: entry.client_name}}
      end)

    params =
      case uploaded do
        [%{bytes: bytes, filename: filename} | _] ->
          params
          |> Map.put("file_base64", Base.encode64(bytes))
          |> Map.put("filename", filename)
          |> Map.put("method", params["method"] || "scanned")

        _ ->
          params
      end

    do_sign(socket, params)
  end

  def handle_event("validate", _, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={assigns[:current_scope]} hub={true}>
      <section id="guest-approval-page" class="mx-auto max-w-lg px-4 py-8">
        <p class="mb-4 text-sm font-semibold tracking-[0.08em] text-primary">NOTINGEN</p>
        <%= if @error do %>
          <p id="guest-approval-error" class="text-error">{@error}</p>
        <% else %>
          <p class="text-sm opacity-60">Üyeliksiz onay</p>
          <h1 id="guest-approval-title" class="text-2xl font-bold">{@view.title}</h1>
          <p class="mt-1 text-xs opacity-60">
            Yalnızca paylaşılan bloklar görünür. Şifre ve kasa kapalıdır.
          </p>

          <div :if={@view.body} id="guest-approval-body" class="mt-4 whitespace-pre-wrap text-sm">
            {@view.body}
          </div>

          <ul id="guest-approval-blocks" class="mt-4 grid gap-2">
            <li
              :for={block <- @view.blocks}
              id={"guest-block-#{block.id}"}
              class="rounded-xl border border-base-300 p-3 text-sm"
            >
              {block.text}
            </li>
          </ul>

          <div
            :if={@signed}
            id="guest-approval-signed"
            class="mt-6 rounded-xl border border-success/40 p-4"
          >
            İmza kaydedildi. Bu bir yerel kanıttır; çizim nitelikli 5070 e-imza sayılmaz.
          </div>

          <div :if={!@signed} class="mt-6 grid gap-4">
            <.form for={@form} id="guest-pin-form" phx-submit="sign_pin" class="grid gap-2">
              <.input field={@form[:signer_name]} id="guest-signer-name" label="Adınız" />
              <p id="guest-friendly-name" class="text-xs opacity-60">
                Boş bırakırsan adın {@friendly_name} olur. İstersen kendi adını yaz.
              </p>
              <.input :if={@view.pin_required?} field={@form[:pin]} type="password" label="PIN" />
              <button id="guest-pin-submit" type="submit" class="btn btn-primary min-h-11">
                Onayla
              </button>
            </.form>

            <div id="guest-wet-pad" class="rounded-xl border border-base-300 p-3">
              <p class="text-sm font-medium">Islak imza</p>
              <canvas
                id="guest-signature-canvas"
                phx-hook="SignaturePad"
                phx-update="ignore"
                width="360"
                height="160"
                class="mt-2 w-full rounded-lg bg-white touch-none"
              >
              </canvas>
              <.form for={@form} id="guest-wet-form" phx-submit="sign_wet" class="mt-2 grid gap-2">
                <input
                  type="hidden"
                  name="guest[signer_name]"
                  value={@friendly_name}
                  id="guest-wet-name"
                />
                <input type="hidden" name="guest[signature_svg]" id="guest-signature-svg" />
                <input type="hidden" name="guest[signature_png]" id="guest-signature-png" />
                <button id="guest-wet-submit" type="submit" class="btn btn-outline min-h-11">
                  Çizimi kaydet
                </button>
              </.form>
            </div>

            <.form
              for={@form}
              id="guest-upload-form"
              phx-submit="sign_upload"
              phx-change="validate"
              class="grid gap-2"
            >
              <.input field={@form[:signer_name]} id="guest-upload-signer-name" label="Adınız" />
              <select id="guest-upload-method" name="guest[method]" class="select select-bordered">
                <option value="scanned">Taranmış ıslak imza</option>
                <option value="esign">E-imza (.p7s / imzalı PDF)</option>
              </select>
              <div id="guest-document-upload" class="rounded-xl border border-base-300 p-3">
                <label class="text-sm" for={@uploads.document.ref}>Belge seç</label>
                <.live_file_input
                  upload={@uploads.document}
                  class="file-input file-input-bordered mt-2 w-full"
                />
              </div>
              <p class="text-xs opacity-60">
                E-imza yüklemesi harici imzayı kaydeder. Çizim veya tarama nitelikli 5070 e-imza değildir.
              </p>
              <button id="guest-upload-submit" type="submit" class="btn btn-outline min-h-11">
                Belgeyi kaydet
              </button>
            </.form>
          </div>
        <% end %>
      </section>
    </Layouts.app>
    """
  end

  defp do_sign(socket, params) do
    params =
      params
      |> Map.put("locale", socket.assigns[:locale] || "tr")
      |> Map.put_new("signer_name", socket.assigns.friendly_name)

    case GuestApprovals.sign(socket.assigns.token, params) do
      {:ok, _} ->
        {:ok, view} = GuestApprovals.fetch_public(socket.assigns.token)
        {:noreply, assign(socket, view: view, signed: true, error: nil)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "İmza alınamadı: #{inspect(reason)}")}
    end
  end
end
