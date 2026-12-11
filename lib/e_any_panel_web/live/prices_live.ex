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
     |> assign(:editing_id, nil)
     |> assign(:edit_form, nil)
     |> assign(:lowest, %{})
     |> assign(:grok_prompt, nil)
     |> assign(:grok_href, nil)
     |> assign(:grok_product_id, nil)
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

  def handle_event("check_all", _, socket) do
    result = Prices.check_all(socket.assigns.current_user.id)

    {:noreply,
     socket
     |> put_flash(
       :info,
       "Kontrol: #{result.checked}, okunamayan: #{result.failed}, düşüş: #{result.drops}."
     )
     |> reload()}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    case Prices.get(socket.assigns.current_user.id, id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Ürün bulunamadı.")}

      product ->
        form =
          to_form(
            %{
              "title" => product.title,
              "target_price" => decimal_input(product.target_price),
              "currency" => product.currency
            },
            as: :product,
            id: "price-edit"
          )

        {:noreply, assign(socket, editing_id: product.id, edit_form: form)}
    end
  end

  def handle_event("cancel_edit", _, socket) do
    {:noreply, assign(socket, editing_id: nil, edit_form: nil)}
  end

  def handle_event("update", %{"product" => attrs}, socket) do
    case Prices.update(socket.assigns.current_user.id, socket.assigns.editing_id, attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(editing_id: nil, edit_form: nil)
         |> put_flash(:info, "Ürün güncellendi.")
         |> reload()}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, edit_form: to_form(changeset, as: :product, id: "price-edit"))}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Ürün güncellenemedi.")}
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

  def handle_event("grok", %{"id" => id}, socket) do
    case Prices.grok_prompt(socket.assigns.current_user.id, id) do
      {:ok, prepared} ->
        {:noreply,
         assign(socket,
           grok_prompt: prepared.prompt,
           grok_href: prepared.href,
           grok_product_id: prepared.product.id
         )}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Ürün bulunamadı.")}
    end
  end

  def handle_event("grok_reply", %{"product_id" => id, "reply" => reply}, socket) do
    case Prices.record_grok_reply(socket.assigns.current_user.id, id, reply) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(grok_prompt: nil, grok_href: nil, grok_product_id: nil)
         |> put_flash(:info, "Grok yanıtındaki fiyat kaydedildi.")
         |> reload()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Yanıtta fiyat bulunamadı.")}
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
    user_id = socket.assigns.current_user.id

    socket
    |> assign(:lowest, Prices.lowest_prices(user_id))
    |> stream(:tracked_products, Prices.list(user_id), reset: true)
  end

  defp decimal_input(nil), do: ""
  defp decimal_input(value), do: Decimal.to_string(value)

  defp bookmarklet do
    base = EAnyPanelWeb.Endpoint.url() <> "/admin/prices"

    "javascript:(function(){var u=encodeURIComponent(location.href);var t=encodeURIComponent(document.title);window.open(" <>
      Jason.encode!(base) <> "+'?url='+u+'&title='+t);})();"
  end

  defp money(nil), do: "—"
  defp money(value), do: Decimal.to_string(value)

  defp ai_label([]), do: ""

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
        Grok üyeliği bu tarayıcıda, sizin oturumunuzla çalışır. API anahtarı gerekmez.
        “Grok üyeliğiyle oku” istemi hazırlar ve grok.com üzerinde sizin üyeliğinizle açar.
        Dönen yanıtı buraya yapıştırınca fiyat geçmişe yazılır. {ai_label(@ai_providers)}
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
        <div class="sm:col-span-2 flex flex-wrap gap-2">
          <button id="watch-product" class="btn btn-primary" type="submit">Sepete at</button>
          <button id="check-all-prices" class="btn btn-outline" type="button" phx-click="check_all">
            Tümüne bak
          </button>
        </div>
      </.form>
      <.form
        :if={@edit_form}
        for={@edit_form}
        id="price-edit-form"
        phx-submit="update"
        class="mb-6 grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4 sm:grid-cols-3"
      >
        <.input field={@edit_form[:title]} label="Başlık" required />
        <.input field={@edit_form[:target_price]} label="Hedef fiyat" />
        <.input field={@edit_form[:currency]} label="Para birimi" />
        <div class="flex gap-2 sm:col-span-3">
          <button id="save-price-edit" class="btn btn-primary btn-sm" type="submit">Güncelle</button>
          <button id="cancel-price-edit" class="btn btn-sm" type="button" phx-click="cancel_edit">
            Vazgeç
          </button>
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
                )} · hedef: {money(product.target_price)} · en düşük: {money(
                  Map.get(@lowest, product.id)
                )}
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
                id={"edit-price-#{product.id}"}
                class="btn btn-sm"
                phx-click="edit"
                phx-value-id={product.id}
              >
                Düzenle
              </button>
              <button
                id={"grok-#{product.id}"}
                class="btn btn-sm"
                phx-click="grok"
                phx-value-id={product.id}
              >
                Grok üyeliğiyle oku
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
      <section
        :if={@grok_prompt}
        id="grok-membership"
        class="mt-6 rounded-xl border border-base-300 p-4"
      >
        <h2 class="font-semibold">Grok üyeliği</h2>
        <p class="mt-1 text-sm opacity-70">
          Bağlantı grok.com’u sizin hesabınızla açar. Yanıtı kopyalayıp aşağıya yapıştırın.
        </p>
        <textarea
          id="grok-prompt"
          class="textarea textarea-bordered mt-3 w-full font-mono text-xs"
          rows="6"
          readonly
        >{@grok_prompt}</textarea>
        <a
          id="grok-open"
          href={@grok_href}
          target="_blank"
          rel="noopener noreferrer"
          class="btn btn-primary btn-sm mt-3"
        >
          Grok’ta aç
        </a>
        <form id="grok-reply-form" phx-submit="grok_reply" class="mt-3 grid gap-2">
          <input type="hidden" name="product_id" value={@grok_product_id} />
          <textarea
            id="grok-reply"
            name="reply"
            class="textarea textarea-bordered w-full"
            rows="4"
            placeholder="Grok yanıtını yapıştırın"
            required
          ></textarea>
          <button id="save-grok-reply" class="btn btn-sm w-fit" type="submit">
            Yanıttaki fiyatı kaydet
          </button>
        </form>
      </section>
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
