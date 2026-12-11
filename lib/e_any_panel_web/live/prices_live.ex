defmodule EAnyPanelWeb.PricesLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Prices
  alias EAnyPanel.Prices.Product

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Fiyat takibi")
     |> assign(:form, empty_form())
     |> assign(:history, [])
     |> assign(:history_title, nil)
     |> reload()}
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
    case Prices.create(socket.assigns.current_user.id, attrs) do
      {:ok, _} ->
        {:noreply,
         socket |> assign(form: empty_form()) |> put_flash(:info, "Ürün izleniyor.") |> reload()}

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
        {:noreply, put_flash(socket, :error, "Fiyat okunamadı.")}
    end
  end

  def handle_event("history", %{"id" => id}, socket) do
    product = Prices.get!(socket.assigns.current_user.id, id)
    {:noreply, assign(socket, history: Prices.snapshots(product), history_title: product.title)}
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

  defp money(nil), do: "—"
  defp money(value), do: Decimal.to_string(value)

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="prices" title="Fiyat takibi">
      <p class="mb-4 text-sm opacity-70">
        Fiyat önce JSON-LD, sonra Open Graph, sonra meta etiketinden okunur. Hedefin veya son fiyatın altına inince işaretlenir.
      </p>
      <.form
        for={@form}
        id="price-form"
        phx-change="validate"
        phx-submit="save"
        class="mb-6 grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4 sm:grid-cols-2"
      >
        <.input field={@form[:url]} type="url" label="Ürün adresi" required />
        <.input field={@form[:title]} label="Başlık" required />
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
          <button class="btn btn-primary" type="submit">İzle</button>
        </div>
      </.form>
      <div id="tracked-products" phx-update="stream" class="grid gap-3">
        <div
          id="tracked-products-empty"
          class="hidden only:block rounded-xl border border-dashed border-base-300 p-6 text-center opacity-70"
        >
          İzlenen ürün yok.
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
            <div>
              <h2 class="font-semibold">{product.title}</h2>
              <a href={product.url} class="link text-xs" target="_blank" rel="noopener noreferrer">
                {product.url}
              </a>
              <p class="mt-2 text-sm">
                Son: {money(product.last_price)} {product.currency} · önceki: {money(
                  product.previous_price
                )} · hedef: {money(product.target_price)}
              </p>
              <p
                :if={product.price_drop}
                id={"drop-#{product.id}"}
                class="mt-1 text-sm font-medium text-success"
              >
                Düşüş: {product.drop_reason}
              </p>
            </div>
            <div class="flex gap-2">
              <button
                id={"check-#{product.id}"}
                class="btn btn-sm"
                phx-click="check"
                phx-value-id={product.id}
              >
                Şimdi bak
              </button>
              <button class="btn btn-sm" phx-click="history" phx-value-id={product.id}>Geçmiş</button>
              <button
                class="btn btn-sm btn-ghost text-error"
                phx-click="delete"
                phx-value-id={product.id}
              >
                Sil
              </button>
            </div>
          </div>
        </article>
      </div>
      <section :if={@history_title} id="price-history" class="mt-6">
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
              <td>{Calendar.strftime(snapshot.fetched_at, "%Y-%m-%d %H:%M")}</td>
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
