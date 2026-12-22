defmodule EAnyPanelWeb.ApiController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.{Content, Documents, Panel, Prices, Reminders, Shopping}

  def index_notes(conn, _params) do
    notes = Documents.list(current_user(conn).id)
    json(conn, %{notes: Enum.map(notes, &note_json/1)})
  end

  def show_note(conn, %{"id" => id}) do
    case Documents.get(current_user(conn).id, id) do
      nil -> not_found(conn)
      doc -> json(conn, %{note: note_json(doc)})
    end
  end

  def create_note(conn, params) do
    attrs = %{
      "title" => params["title"],
      "body" => params["body"] || "",
      "folder" => params["folder"] || "",
      "kind" => params["kind"] || "markdown"
    }

    case Documents.save(current_user(conn).id, nil, attrs) do
      {:ok, doc} -> conn |> put_status(:created) |> json(%{note: note_json(doc)})
      {:error, changeset} -> unprocessable(conn, changeset)
    end
  end

  def index_links(conn, _params) do
    json(conn, %{links: Enum.map(Panel.list_bookmarks(), &link_json/1)})
  end

  def create_link(conn, params) do
    url = params["url"]
    {title, note} = link_title(url, params)

    attrs = %{
      "title" => title,
      "url" => url,
      "folder" => params["folder"] || "",
      "category" => params["folder"] || params["category"] || "",
      "tags" => params["tags"] || "",
      "note" => note
    }

    user = current_user(conn)

    case Panel.create_bookmark(attrs) do
      {:ok, bookmark} ->
        if EAnyPanel.Accounts.personal_workspace?(user) do
          _ = Content.add_link_block(user.id, attrs)
        end

        conn |> put_status(:created) |> json(%{link: link_json(bookmark)})

      {:error, changeset} ->
        unprocessable(conn, changeset)
    end
  end

  def index_reminders(conn, _params) do
    user_id = current_user(conn).id

    json(conn, %{
      reminders: Enum.map(Reminders.list_open(user_id), &reminder_json/1),
      due: Enum.map(Reminders.due(user_id), &reminder_json/1)
    })
  end

  def create_reminder(conn, params) do
    attrs = %{
      "title" => params["title"],
      "body" => params["body"],
      "due_at" => params["due_at"],
      "recurrence" => params["recurrence"] || "none"
    }

    user_id = current_user(conn).id

    case Reminders.create(user_id, attrs) do
      {:ok, reminder} ->
        _ =
          Content.add_todo(user_id, reminder.title, reminder.due_at, reminder.body || "")

        conn |> put_status(:created) |> json(%{reminder: reminder_json(reminder)})

      {:error, changeset} ->
        unprocessable(conn, changeset)
    end
  end

  def index_shopping(conn, params) do
    user_id = current_user(conn).id

    items =
      case params["list_id"] do
        nil ->
          Shopping.list_items(user_id)

        "" ->
          Shopping.list_items(user_id)

        list_id ->
          Shopping.list_items(user_id, list_id) |> EAnyPanel.Repo.preload(:shopping_list)
      end

    json(conn, %{shopping_items: Enum.map(items, &item_json/1)})
  end

  def create_shopping(conn, params) do
    user_id = current_user(conn).id
    list_name = params["list"] || "Alışveriş"

    case Shopping.add_item(user_id, list_name, %{
           "name" => params["name"],
           "quantity" => params["quantity"] || "1"
         }) do
      {:ok, item} ->
        _ = Content.add_shopping_item(user_id, item.name, item.quantity, list_name)
        item = EAnyPanel.Repo.preload(item, :shopping_list)
        conn |> put_status(:created) |> json(%{shopping_item: item_json(item)})

      {:error, changeset} ->
        unprocessable(conn, changeset)
    end
  end

  def index_prices(conn, _params) do
    products = Prices.list(current_user(conn).id)
    json(conn, %{prices: Enum.map(products, &price_json/1)})
  end

  def show_price(conn, %{"id" => id}) do
    case Prices.get(current_user(conn).id, id) do
      nil ->
        not_found(conn)

      product ->
        json(conn, %{
          price: price_json(product),
          history:
            Enum.map(Prices.snapshots(product, 50), fn snapshot ->
              %{
                amount: decimal(snapshot.amount),
                currency: snapshot.currency,
                source: snapshot.source,
                fetched_at: iso(snapshot.fetched_at)
              }
            end)
        })
    end
  end

  def create_price(conn, params) do
    attrs = %{
      "url" => params["url"],
      "title" => params["title"],
      "target_price" => params["target_price"],
      "currency" => params["currency"] || "TRY",
      "extractor" => params["extractor"] || "auto"
    }

    result =
      if params["watch"] in [true, "true", "1"] do
        Prices.watch(current_user(conn).id, attrs)
      else
        Prices.create(current_user(conn).id, attrs)
      end

    case result do
      {:ok, product} ->
        _ = Content.add_price_watch(current_user(conn).id, product)
        conn |> put_status(:created) |> json(%{price: price_json(product)})

      {:error, %Ecto.Changeset{} = changeset} ->
        unprocessable(conn, changeset)

      {:error, reason} ->
        conn |> put_status(:unprocessable_entity) |> json(%{error: reason})
    end
  end

  def check_price(conn, %{"id" => id}) do
    case Prices.get(current_user(conn).id, id) do
      nil ->
        not_found(conn)

      product ->
        case Prices.refresh(product) do
          {:ok, updated} -> json(conn, %{price: price_json(updated)})
          {:error, reason} -> conn |> put_status(:unprocessable_entity) |> json(%{error: reason})
        end
    end
  end

  defp current_user(conn), do: conn.assigns.current_user

  defp not_found(conn) do
    conn |> put_status(:not_found) |> json(%{error: "not_found"})
  end

  defp unprocessable(conn, changeset) do
    conn |> put_status(:unprocessable_entity) |> json(%{errors: errors_on(changeset)})
  end

  defp link_title(url, params) do
    title = blank(params["title"])
    note = params["description"] || params["note"]

    if title do
      {title, note}
    else
      case EAnyPanel.LinkPreview.fetch(url) do
        {:ok, preview} -> {preview.title || url, note || preview.description}
        _ -> {url, note}
      end
    end
  end

  defp blank(nil), do: nil
  defp blank(""), do: nil
  defp blank(value), do: value

  defp note_json(doc) do
    %{
      id: doc.id,
      title: doc.title,
      folder: doc.folder,
      kind: doc.kind,
      body: doc.body,
      relative_path: doc.relative_path,
      updated_at: iso(doc.updated_at)
    }
  end

  defp link_json(bookmark) do
    %{
      id: bookmark.id,
      title: bookmark.title,
      url: bookmark.url,
      folder: bookmark.folder,
      category: bookmark.category,
      tags: bookmark.tags,
      description: bookmark.note
    }
  end

  defp reminder_json(reminder) do
    %{
      id: reminder.id,
      title: reminder.title,
      body: reminder.body,
      due_at: iso(reminder.due_at),
      recurrence: reminder.recurrence,
      done: not is_nil(reminder.done_at),
      done_at: iso(reminder.done_at)
    }
  end

  defp item_json(item) do
    list = if Ecto.assoc_loaded?(item.shopping_list), do: item.shopping_list.name, else: nil

    %{
      id: item.id,
      list_id: item.shopping_list_id,
      list: list,
      name: item.name,
      quantity: item.quantity,
      checked: item.checked
    }
  end

  defp price_json(product) do
    %{
      id: product.id,
      url: product.url,
      title: product.title,
      target_price: decimal(product.target_price),
      currency: product.currency,
      last_price: decimal(product.last_price),
      previous_price: decimal(product.previous_price),
      price_drop: product.price_drop,
      drop_reason: product.drop_reason,
      extractor: product.extractor,
      last_error: product.last_error,
      last_checked_at: iso(product.last_checked_at)
    }
  end

  defp iso(nil), do: nil
  defp iso(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)

  defp decimal(nil), do: nil
  defp decimal(%Decimal{} = decimal), do: Decimal.to_string(decimal)

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        atom = existing_atom(key)
        value = if atom, do: Keyword.get(opts, atom), else: nil
        to_string(value || key)
      end)
    end)
  end

  defp existing_atom(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> nil
  end
end
