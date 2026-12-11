defmodule EAnyPanelWeb.PricesLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Prices
  alias EAnyPanel.Prices.{AiReader, Product}

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Fiyat takibi")
     |> assign(:form, empty_form())
     |> assign(:history, [])
     |> assign(:history_title, nil)
     |> assign(:bookmarklet, bookmarklet())
     |> assign(:ai_providers, AiReader.providers())
     |> reload()}
  end

  def handle_params(params, _uri, socket) do
    url = params["url"] |> to_string() |> String.trim()
    title = params["title"] |> to_string() |> String.trim()

    socket =
      if url == "" do
        socket
      else
        assign(socket,
          form:
            to_form(
              %{
                "url" => url,
                "title" => title,
                "target_price" => "",
                "currency" => "TRY",
                "extractor" => "auto"
              },
              as: :product
            )
        )
      end

    {:noreply, socket}
  end

  def handle_event("validate", %{"product" => attrs}, socket) do
    form =
      %Product{}
      |> Product.changeset(attrs)
      |> Map.put(:action, :validate)
      |> to_form(as: :product)

    {:noreply, assign(socket, form: form)}
  end

  def handle_event("save", %{"product" => attrs}, socket) do
    case Prices.watch(socket.assigns.current_user.id, attrs) do
      {:ok, product} ->
        message =
          cond do
            product.last_price -> "Ürün sepete alındı ve fiyat okundu."
            product.last_error -> "Ürün sepete alındı. #{product.last_error}."
            true -> "Ürün sepete alındı."
          end

        {:noreply,
         socket
         |> assign(form: empty_form())
         |> put_flash(:info, message)
         |> push_patch(to: ~p"/admin/prices")
         |> reload()}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :product))}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Yalnızca herkese açık http(s) adresi.")}
    end
  end

  def handle_event("check", %{"id" => id}, socket) do
    product = Prices.get!(socket.assigns.current_user.id, id)

    case Prices.refresh(product) do
      {:ok, updated} ->
        message = if updated.price_drop, do: "Fiyat düştü.", else: "Fiyat güncellendi."
        {:noreply, socket |> put_flash(:info, message) |> reload()}

      {:error, _} ->
        {:noreply, socket |> put_flash(:error, "Fiyat okunamadı.") |> reload()}
    end
  end

  def handle_event("seen", %{"product_id" => id, "amount" => amount} = params, socket) do
    case Prices.record_seen(
           socket.assigns.current_user.id,
           id,
           amount,
           params["currency"]
         ) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Görülen fiyat kaydedildi.") |> reload()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Fiyat sayı olmalı.")}
    end
  end

  def handle_event("history", %{"id" => id}, socket) do
    product = Prices.get!(socket.assigns.current_user.id, id)

    {:noreply,
     assign(socket, history: Prices.snapshots(product, 50), history_title: product.title)}
  end

  def handle_event("delete", %{"id" => id}, socket) do
    Prices.delete(socket.assigns.current_user.id, id)
    {:noreply, socket |> assign(history: [], history_title: nil) |> reload()}
  end

  defp empty_form do
    to_form(Product.changeset(%Product{currency: "TRY", extractor: "auto"}, %{}), as: :product)
  end

  defp reload(socket) do
    stream(socket, :tracked_products, Prices.list(socket.assigns.current_user.id), reset: true)
  end

  defp bookmarklet do
    base = EAnyPanelWeb.Endpoint.url() <> "/admin/prices"

    "javascript:(function(){var u=encodeURIComponent(location.href);var t=encodeURIComponent(document.title);window.open(" <>
      Jason.encode!(base) <> "+'?url='+u+'&title='+t);})();"
  end

  defp money(nil), do: "—"
  defp money(value), do: Decimal.to_string(value)

  defp ai_label([]),
    do: "Grok ve OpenAI API anahtarı yok. Sayfa işaretinden okunamayan fiyat elle kaydedilebilir."

  defp ai_label(providers) do
    names =
      Enum.map_join(providers, " ve ", fn
        :grok -> "Grok"
        :openai -> "OpenAI"
      end)

    "#{names} API, sayfada fiyat işareti yoksa okumayı dener."
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="prices" title="Fiyat takibi">
      <p class="mb-4 text-sm opacity-70">
        Herkese açık bir ürün adresini sepete alın. Fiyat önce JSON-LD, sonra Open Graph, sonra meta etiketinden okunur.
        Zamanlayıcı fiyatı aralıklarla yeniden kontrol eder. Hedefin veya son fiyatın altına inince işaretlenir.
      </p>
      <p id="price-ai-status" class="mb-4 text-sm opacity-70">
        {ai_label(@ai_providers)} ChatGPT ve Grok sohbet üyelikleri sunucuya bağlanmaz; resmi API anahtarı gerekir.
      </p>
      <.form
        for={@form}
        id="price-form"
        phx-change="validate"
        phx-submit="save"
        class="mb-6 grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4 sm:grid-cols-2"
      >
        <.input field={@form[:url]} type="url" label="Ürün adresi" required />
        <.input field={@form[:title]} label="Başlık" />
        <.input field={@form[:target_price]} label="Hedef fiyat" />
        <.input field={@form[:currency]} label="Para birimi" />
        <.input
          field={@form[:extractor]}
          type="select"
          label="Okuyucu"
          options={[
            {"Otomatik", "auto"},
            {"JSON-LD", "json_ld"},
            {"Open Graph", "open_graph"},
            {"Meta", "meta"}
          ]}
        />
        <div class="sm:col-span-2">
          <button id="watch-product" class="btn btn-primary" type="submit">Sepete at</button>
        </div>
      </.form>
      <section class="mb-6 rounded-xl border border-base-300 p-4">
        <h2 class="font-semibold">Her siteden sepete at</h2>
        <p class="mt-1 text-sm opacity-70">
          Bu adresi yer imi çubuğuna sürükleyin. Açık ürün sayfasında tıklayınca adres bu forma gelir.
        </p>
        <textarea
          id="price-bookmarklet"
          class="textarea textarea-bordered mt-3 w-full font-mono text-xs"
          rows="4"
          readonly
        >{@bookmarklet}</textarea>
      </section>
      <div id="tracked-products" phx-update="stream" class="grid gap-3">
        <div
          id="tracked-products-empty"
          class="hidden only:block rounded-xl border border-dashed border-base-300 p-6 text-center opacity-70"
        >
          Sepette izlenen ürün yok.
        </div>
        <article
          :for={{dom_id, product} <- @streams.tracked_products}
          id={dom_id}
          class={[
            "rounded-xl border bg-base-100 p-4",
            product.price_drop && "border-success",
            not product.price_drop && "border-base-300"
          ]}
        >
          <div class="flex flex-wrap items-start justify-between gap-2">
            <div class="min-w-0">
              <h2 class="font-semibold break-words">{product.title}</h2>
              <a
                href={product.url}
                class="link text-xs break-all"
                target="_blank"
                rel="noopener noreferrer"
              >
                {product.url}
              </a>
              <p class="mt-2 text-sm">
                Son: {money(product.last_price)} {product.currency} · önceki: {money(
                  product.previous_price
                )} · hedef: {money(product.target_price)}
              </p>
              <p :if={product.last_checked_at} class="text-xs opacity-60">
                Son kontrol: {EAnyPanel.LocalTime.format(product.last_checked_at)} Türkiye
              </p>
              <p
                :if={product.last_error}
                id={"price-error-#{product.id}"}
                class="mt-1 text-sm text-error"
              >
                {product.last_error}
              </p>
              <p
                :if={product.price_drop}
                id={"drop-#{product.id}"}
                class="mt-1 text-sm font-medium text-success"
              >
                Düşüş: {product.drop_reason}
              </p>
            </div>
            <div class="flex flex-wrap gap-2">
              <button
                id={"check-#{product.id}"}
                class="btn btn-sm"
                phx-click="check"
                phx-value-id={product.id}
              >
                Şimdi bak
              </button>
              <button
                id={"history-#{product.id}"}
                class="btn btn-sm"
                phx-click="history"
                phx-value-id={product.id}
              >
                Geçmiş
              </button>
              <button
                class="btn btn-sm btn-ghost text-error"
                phx-click="delete"
                phx-value-id={product.id}
              >
                Sil
              </button>
            </div>
          </div>
          <form
            id={"seen-#{product.id}"}
            phx-submit="seen"
            class="mt-3 flex flex-wrap items-end gap-2"
          >
            <input type="hidden" name="product_id" value={product.id} />
            <input type="hidden" name="currency" value={product.currency} />
            <label class="form-control">
              <span class="label-text text-xs">Gördüğüm fiyat</span>
              <input
                class="input input-bordered input-sm w-32"
                name="amount"
                inputmode="decimal"
                placeholder="0,00"
              />
            </label>
            <button class="btn btn-sm" type="submit">Kaydet</button>
          </form>
        </article>
      </div>
      <section :if={@history_title} id="price-history" class="mt-6 overflow-x-auto">
        <h2 class="mb-2 font-semibold">{@history_title}</h2>
        <table class="table table-sm">
          <thead>
            <tr>
              <th>Zaman</th>
              <th>Fiyat</th>
              <th>Kaynak</th>
            </tr>
          </thead>
          <tbody>
            <tr :for={snapshot <- @history}>
              <td>{EAnyPanel.LocalTime.format(snapshot.fetched_at)} Türkiye</td>
              <td>{money(snapshot.amount)} {snapshot.currency}</td>
              <td>{snapshot.source}</td>
            </tr>
          </tbody>
        </table>
      </section>
    </.toolkit>
    """
  end
end
