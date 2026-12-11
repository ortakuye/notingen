defmodule EAnyPanelWeb.ListsLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{LocalTime, Reminders, Shopping}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if connected?(socket) do
      Phoenix.PubSub.subscribe(EAnyPanel.PubSub, "reminders:#{user.id}")
    end

    {:ok,
     socket
     |> assign(
       current_scope: %{user: user},
       page_title: "Listeler",
       tab: "todos",
       reminder_form: blank_reminder_form(),
       selected_list_id: nil
     )
     |> reload()}
  end

  def handle_info({:reminder_due, _id, title}, socket) do
    {:noreply, socket |> put_flash(:info, "Anımsatıcı: #{title}") |> reload()}
  end

  def handle_event("tab", %{"tab" => tab}, socket) when tab in ~w(todos shopping) do
    {:noreply, assign(socket, tab: tab)}
  end

  def handle_event("add_reminder", %{"reminder" => attrs}, socket) do
    case Reminders.create(socket.assigns.current_user.id, attrs) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(reminder_form: blank_reminder_form())
         |> put_flash(:info, "Eklendi.")
         |> reload()}

      {:error, changeset} ->
        {:noreply, assign(socket, reminder_form: to_form(changeset, as: :reminder))}
    end
  end

  def handle_event("done_reminder", %{"id" => id}, socket) do
    Reminders.mark_done(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  def handle_event("delete_reminder", %{"id" => id}, socket) do
    Reminders.delete(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  def handle_event("create_list", %{"list" => %{"name" => name}}, socket) do
    case Shopping.create_list(socket.assigns.current_user.id, %{"name" => name}) do
      {:ok, list} ->
        {:noreply, socket |> assign(selected_list_id: list.id) |> reload()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Liste adı gerekli.")}
    end
  end

  def handle_event("select_list", %{"id" => id}, socket) do
    {:noreply, socket |> assign(selected_list_id: id) |> reload()}
  end

  def handle_event("add_item", %{"item" => attrs}, socket) do
    list = selected_list(socket)

    if list do
      case Shopping.add_item(socket.assigns.current_user.id, list.name, attrs) do
        {:ok, _} -> {:noreply, reload(socket)}
        {:error, _} -> {:noreply, put_flash(socket, :error, "Ürün adı gerekli.")}
      end
    else
      {:noreply, put_flash(socket, :error, "Önce bir liste seçin.")}
    end
  end

  def handle_event("toggle_item", %{"id" => id}, socket) do
    Shopping.toggle_item(socket.assigns.current_user.id, id)
    {:noreply, reload(socket)}
  end

  defp reload(socket) do
    user_id = socket.assigns.current_user.id
    lists = Shopping.list_lists(user_id)

    selected_id =
      cond do
        socket.assigns.selected_list_id &&
            Enum.any?(lists, &(&1.id == to_int(socket.assigns.selected_list_id))) ->
          to_int(socket.assigns.selected_list_id)

        lists != [] ->
          hd(lists).id

        true ->
          nil
      end

    selected = Enum.find(lists, &(&1.id == selected_id))

    socket
    |> assign(
      reminders: Reminders.list_open(user_id),
      shopping_lists: lists,
      selected_list_id: selected_id,
      shopping_items: if(selected, do: Shopping.list_items(user_id, selected.id), else: [])
    )
  end

  defp selected_list(socket) do
    Enum.find(socket.assigns.shopping_lists, &(&1.id == socket.assigns.selected_list_id))
  end

  defp blank_reminder_form do
    to_form(
      %{
        "title" => "",
        "body" => "",
        "due_at" =>
          LocalTime.to_istanbul_input(DateTime.utc_now() |> DateTime.add(3600, :second)),
        "recurrence" => "none"
      },
      as: :reminder
    )
  end

  defp to_int(id) when is_integer(id), do: id

  defp to_int(id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> int
      _ -> nil
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="lists"
      title="Listeler"
      show_fab={false}
    >
      <div id="lists-tabs" class="mb-4 flex gap-2">
        <button
          type="button"
          id="lists-tab-todos"
          class={["btn btn-sm", @tab == "todos" && "btn-primary", @tab != "todos" && "btn-ghost"]}
          phx-click="tab"
          phx-value-tab="todos"
        >
          Yapılacaklar
        </button>
        <button
          type="button"
          id="lists-tab-shopping"
          class={[
            "btn btn-sm",
            @tab == "shopping" && "btn-primary",
            @tab != "shopping" && "btn-ghost"
          ]}
          phx-click="tab"
          phx-value-tab="shopping"
        >
          Alışveriş
        </button>
      </div>

      <section :if={@tab == "todos"} id="lists-todos" class="grid gap-4">
        <.form
          for={@reminder_form}
          id="lists-reminder-form"
          phx-submit="add_reminder"
          class="grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4"
        >
          <.input field={@reminder_form[:title]} label="Görev" required />
          <.input field={@reminder_form[:due_at]} type="datetime-local" label="Zaman" required />
          <.input
            field={@reminder_form[:recurrence]}
            type="select"
            label="Tekrar"
            options={[
              {"Yok", "none"},
              {"Günlük", "daily"},
              {"Haftalık", "weekly"},
              {"Aylık", "monthly"}
            ]}
          />
          <button type="submit" class="btn btn-primary w-fit">Ekle</button>
        </.form>
        <div id="lists-reminder-items" class="grid gap-2">
          <p :if={@reminders == []} class="text-sm opacity-60">Açık görev yok.</p>
          <article
            :for={item <- @reminders}
            id={"list-reminder-#{item.id}"}
            class="rounded-xl border border-base-300 bg-base-100 p-4"
          >
            <p class="font-semibold">{item.title}</p>
            <p class="text-sm opacity-70">{LocalTime.format(item.due_at)}</p>
            <div class="mt-2 flex gap-2">
              <button
                type="button"
                class="btn btn-sm btn-outline"
                phx-click="done_reminder"
                phx-value-id={item.id}
              >
                Tamam
              </button>
              <button
                type="button"
                class="btn btn-sm btn-ghost text-error"
                phx-click="delete_reminder"
                phx-value-id={item.id}
              >
                Sil
              </button>
            </div>
          </article>
        </div>
      </section>

      <section :if={@tab == "shopping"} id="lists-shopping" class="grid gap-4">
        <.form
          for={to_form(%{"name" => ""}, as: :list)}
          id="lists-shopping-list-form"
          phx-submit="create_list"
          class="flex flex-wrap gap-2"
        >
          <.input name="list[name]" label="Yeni liste" placeholder="Market" />
          <button type="submit" class="btn btn-primary self-end">Liste ekle</button>
        </.form>
        <div class="flex flex-wrap gap-2">
          <button
            :for={list <- @shopping_lists}
            type="button"
            id={"shopping-list-#{list.id}"}
            class={[
              "btn btn-sm",
              @selected_list_id == list.id && "btn-primary",
              @selected_list_id != list.id && "btn-ghost"
            ]}
            phx-click="select_list"
            phx-value-id={list.id}
          >
            {list.name}
          </button>
        </div>
        <.form
          :if={@selected_list_id}
          for={to_form(%{"name" => "", "quantity" => ""}, as: :item)}
          id="lists-shopping-item-form"
          phx-submit="add_item"
          class="grid gap-2 rounded-xl border border-base-300 bg-base-100 p-4"
        >
          <.input name="item[name]" label="Ürün" required />
          <.input name="item[quantity]" label="Adet" />
          <button type="submit" class="btn btn-primary w-fit">Ürün ekle</button>
        </.form>
        <div id="lists-shopping-items" class="grid gap-2">
          <label
            :for={item <- @shopping_items}
            id={"shopping-item-#{item.id}"}
            class="flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 p-3"
          >
            <input
              type="checkbox"
              checked={item.checked}
              phx-click="toggle_item"
              phx-value-id={item.id}
              class="checkbox"
            />
            <span class={item.checked && "line-through opacity-60"}>
              {item.name}
              <span :if={item.quantity not in [nil, ""]} class="opacity-70">· {item.quantity}</span>
            </span>
          </label>
        </div>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
