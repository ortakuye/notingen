defmodule EAnyPanel.Content.Migrate do
  @moduledoc """
  Lossless copy of legacy reminders/shopping/bookmarks/prices into content blocks.
  Source rows stay intact for rollback. Runs are recorded per user/source.
  """

  import Ecto.Query
  alias EAnyPanel.{Content, Panel, Prices, Reminders, Repo, Shopping}
  alias EAnyPanel.Content.Block

  def run_for_user(user_id) do
    Content.ensure_builtins!()

    %{
      reminders: migrate_reminders(user_id),
      shopping: migrate_shopping(user_id),
      bookmarks: migrate_bookmarks(user_id),
      prices: migrate_prices(user_id)
    }
  end

  def migrate_reminders(user_id) do
    if already?(user_id, "reminders"), do: {:ok, 0}, else: do_reminders(user_id)
  end

  def migrate_shopping(user_id) do
    if already?(user_id, "shopping"), do: {:ok, 0}, else: do_shopping(user_id)
  end

  def migrate_bookmarks(user_id) do
    if already?(user_id, "bookmarks"), do: {:ok, 0}, else: do_bookmarks(user_id)
  end

  def migrate_prices(user_id) do
    if already?(user_id, "prices"), do: {:ok, 0}, else: do_prices(user_id)
  end

  defp do_reminders(user_id) do
    rows = Reminders.list_open(user_id) ++ Reminders.list_done(user_id)

    count =
      Enum.reduce(rows, 0, fn r, acc ->
        if legacy_exists?("reminders", r.id) do
          acc
        else
          {:ok, _} =
            Content.add_todo(user_id, r.title, r.due_at, r.body || "")
            |> then(fn
              {:ok, block} ->
                block
                |> Block.changeset(%{
                  legacy_table: "reminders",
                  legacy_id: r.id,
                  checked: not is_nil(r.done_at),
                  notified_at: r.notified_at,
                  attrs:
                    Map.merge(block.attrs || %{}, %{
                      "text" => r.title,
                      "body" => r.body || "",
                      "recurrence" => r.recurrence || "none"
                    })
                })
                |> Repo.update()

              other ->
                other
            end)

          acc + 1
        end
      end)

    record!(user_id, "reminders", count)
    {:ok, count}
  end

  defp do_shopping(user_id) do
    lists = Shopping.list_lists(user_id)

    count =
      Enum.reduce(lists, 0, fn list, acc ->
        items = Shopping.list_items(user_id, list.id)

        Enum.reduce(items, acc, fn item, inner ->
          if legacy_exists?("shopping_items", item.id) do
            inner
          else
            {:ok, page} =
              Content.ensure_collection_page(user_id, list.name, "shopping-#{list.id}")

            {:ok, block} =
              Content.insert_block(user_id, page.id, %{
                "type" => "checklist_item",
                "attrs" => %{"text" => item.name, "quantity" => item.quantity || "1"},
                "checked" => item.checked,
                "legacy_table" => "shopping_items",
                "legacy_id" => item.id
              })

            _ = block
            inner + 1
          end
        end)
      end)

    record!(user_id, "shopping", count)
    {:ok, count}
  end

  defp do_bookmarks(user_id) do
    # Bookmarks are currently shared panel table; attach copies to the owner as private link blocks.
    bookmarks = Panel.list_bookmarks()

    count =
      Enum.reduce(bookmarks, 0, fn b, acc ->
        if legacy_exists?("bookmarks", b.id) do
          acc
        else
          {:ok, _} =
            Content.add_link_block(user_id, %{
              "url" => b.url,
              "title" => b.title,
              "folder" => Map.get(b, :folder) || "",
              "tags" => Map.get(b, :tags) || "",
              "note" => Map.get(b, :note) || ""
            })
            |> then(fn
              {:ok, block} ->
                block
                |> Block.changeset(%{legacy_table: "bookmarks", legacy_id: b.id})
                |> Repo.update()

              other ->
                other
            end)

          acc + 1
        end
      end)

    record!(user_id, "bookmarks", count)
    {:ok, count}
  end

  defp do_prices(user_id) do
    products = Prices.list(user_id)

    count =
      Enum.reduce(products, 0, fn p, acc ->
        if legacy_exists?("tracked_products", p.id) do
          acc
        else
          case Content.add_price_watch(user_id, p) do
            {:ok, _} -> acc + 1
            _ -> acc
          end
        end
      end)

    record!(user_id, "prices", count)
    {:ok, count}
  end

  defp legacy_exists?(table, id) do
    !!Repo.one(
      from b in Block,
        where: b.legacy_table == ^table and b.legacy_id == ^id,
        select: b.id,
        limit: 1
    )
  end

  defp already?(user_id, source) do
    !!Repo.one(
      from r in "content_migration_runs",
        where: r.user_id == ^user_id and r.source == ^source and r.status == "done",
        select: r.id,
        limit: 1
    )
  end

  defp record!(user_id, source, count) do
    Repo.query!(
      """
      INSERT INTO content_migration_runs (user_id, source, status, copied, meta, inserted_at, updated_at)
      VALUES ($1, $2, 'done', $3, '{}'::jsonb, NOW(), NOW())
      """,
      [user_id, source, count]
    )
  end
end
