defmodule EAnyPanelWeb.ShoppingLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Shopping

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Alışveriş")
     |> assign(:selected_id, nil)
     |> reload()}
  end

  def handle_event("create_list", %{"list" => %{"name" => name}}, socket) do
    case Shopping.create_list(socket.assigns.current_user.id, %{"name" => name}) do
      {:ok, list} ->
        {:noreply,
         socket
         |> assign(:selected_id, list.id)
         |> put_flash(:info, "Liste oluşturuldu.")
         |> reload()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Liste adı gerekli ve benzersiz olmalı.")}
    end
  end

  def handle_event("select_list", %{"id" => id}, socket) do
    {:noreply, socket |> assign(:selected_id, id) |> reload()}
  end

  def handle_event("delete_list", %{"id" => id}, socket) do
    Shopping.delete_list(socket.assigns.current_user.id, id)
    {:noreply, socket |> assign(:selected_id, nil) |> reload()}
  end

  def handle_event("add_item", %{"item" => attrs}, socket) do
    list = selected(socket)

    if list do
      case Shopping.add_item(socket.assigns.current_user.id, list.name, attrs) do
        {:ok, _} -> {:noreply, reload(socket)}
        {:error, _} -> {:noreply, put_flash(socket, :error, "Ürün adı gerekli.")}
      end
    else
      {:noreply, put_flash(socket, :error, "Önce bir liste seçin.")}
    end
  end

  def handle_event("toggle", %{"id" => id}, socket) do
    Shopping.toggle_item(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  def handle_event("delete_item", %{"id" => id}, socket) do
    Shopping.delete_item(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  def handle_event("clear_checked", _, socket) do
    case Shopping.clear_checked(
           socket.assigns.current_user.id,
           socket.assigns.selected_id
         ) do
      {:ok, count} ->
        {:noreply, socket |> put_flash(:info, "#{count} işaretli ürün silindi.") |> reload()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Önce bir liste seçin.")}
    end
  end

  defp reload(socket) do
    lists = Shopping.list_lists(socket.assigns.current_user.id)

    selected_id =
      cond do
        socket.assigns.selected_id &&
            Enum.any?(lists, &("#{&1.id}" == "#{socket.assigns.selected_id}")) ->
          socket.assigns.selected_id

        lists == [] ->
          nil

        true ->
          hd(lists).id
      end

    items =
      if selected_id do
        Shopping.list_items(socket.assigns.current_user.id, selected_id)
      else
        []
      end

    socket
    |> assign(lists: lists, selected_id: selected_id)
    |> stream(:shopping_items, items, reset: true)
  end

  defp selected(socket) do
    Enum.find(socket.assigns.lists, &("#{&1.id}" == "#{socket.assigns.selected_id}"))
  end

  def render(assigns) do
    ~H"""
    <.toolkit flash={@flash} scope={@current_scope} current="shopping" title="Alışveriş">
      <div class="grid gap-4 lg:grid-cols-[16rem_1fr]">
        <section class="rounded-xl border border-base-300 bg-base-100 p-4">
          <h2 class="mb-3 font-semibold">Listeler</h2>
          <ul id="shopping-lists" class="mb-4 grid gap-2">
            <li :for={list <- @lists}>
              <button
                id={"list-#{list.id}"}
                class={[
                  "btn btn-sm w-full justify-start",
                  "#{list.id}" == "#{@selected_id}" && "btn-primary"
                ]}
                phx-click="select_list"
                phx-value-id={list.id}
              >
                {list.name}
              </button>
            </li>
          </ul>
          <form id="shopping-list-form" phx-submit="create_list" class="grid gap-2">
            <input
              class="input input-bordered w-full"
              name="list[name]"
              placeholder="Yeni liste"
              required
            />
            <button class="btn btn-outline btn-sm" type="submit">Liste ekle</button>
          </form>
        </section>
        <section>
          <form id="shopping-item-form" phx-submit="add_item" class="mb-4 flex flex-wrap gap-2">
            <input
              class="input input-bordered min-w-0 flex-1"
              name="item[name]"
              placeholder="Ürün"
              required
            />
            <input
              class="input input-bordered w-28"
              name="item[quantity]"
              placeholder="Adet"
              value="1"
            />
            <button class="btn btn-primary" type="submit">Ekle</button>
            <button
              id="clear-checked"
              class="btn btn-outline"
              type="button"
              phx-click="clear_checked"
            >
              İşaretlileri sil
            </button>
          </form>
          <div id="shopping-items" phx-update="stream" class="grid gap-2">
            <div
              id="shopping-items-empty"
              class="hidden only:block rounded-xl border border-dashed border-base-300 p-6 text-center opacity-70"
            >
              Bu listede ürün yok.
            </div>
            <article
              :for={{dom_id, item} <- @streams.shopping_items}
              id={dom_id}
              class="flex items-center justify-between gap-3 rounded-xl border border-base-300 bg-base-100 p-3"
            >
              <label class={["flex items-center gap-3", item.checked && "opacity-50 line-through"]}>
                <input
                  id={"toggle-#{item.id}"}
                  type="checkbox"
                  class="checkbox"
                  checked={item.checked}
                  phx-click="toggle"
                  phx-value-id={item.id}
                />
                <span>{item.name}</span>
                <span class="badge badge-sm">{item.quantity}</span>
              </label>
              <button
                class="btn btn-xs btn-ghost text-error"
                phx-click="delete_item"
                phx-value-id={item.id}
              >
                Sil
              </button>
            </article>
          </div>
        </section>
      </div>
    </.toolkit>
    """
  end
end
