defmodule EAnyPanel.Content do
  @moduledoc """
  Notion-like pages made of reusable blocks. Pages are hub_entries (notes);
  modules (alışveriş, anımsatıcı, bağlantı, fiyat, domain) are block types + views.
  """

  import Ecto.Query
  alias EAnyPanel.{Hub, HubEntry, LocalTime, Repo}
  alias EAnyPanel.Content.{Block, Registry, Template}
  alias EAnyPanel.Content.Templates

  # Core note variants — everything else is a filter of the same pages/blocks.
  # Labels are English source strings (Gettext default locale).
  @views %{
    "all" => %{label: "Notes", types: nil},
    "reminders" => %{label: "Reminders", types: ["todo"]},
    "links" => %{label: "Links", types: ["link"]},
    "passwords" => %{label: "Passwords", types: ["password"]},
    "domains" => %{label: "Domains", types: ["domain"]}
  }

  @view_order ~w(all reminders links passwords domains)

  @view_aliases %{
    "todos" => "reminders",
    "due" => "reminders",
    "shopping" => "all",
    "prices" => "all",
    "domainler" => "domains",
    "domain" => "domains"
  }

  def views, do: Enum.map(@view_order, &{&1, Map.fetch!(@views, &1)})

  def normalize_view(key) when is_binary(key) do
    key = Map.get(@view_aliases, key, key)
    if Map.has_key?(@views, key), do: key, else: "all"
  end

  def normalize_view(_), do: "all"

  def view_label(key), do: get_in(@views, [normalize_view(key), :label]) || "Notes"

  def list_pages(user_id, query \\ "") do
    Hub.list(user_id, "note", query, "")
  end

  def get_page!(user_id, id), do: Hub.get!(user_id, id)

  def list_blocks(user_id, page_id) do
    Repo.all(
      from b in Block,
        where: b.user_id == ^user_id and b.page_id == ^page_id,
        order_by: [asc: b.position, asc: b.id]
    )
  end

  def list_view(user_id, view, opts \\ []) do
    view = normalize_view(view)
    types = get_in(@views, [view, :types])
    due_only? = false
    open_only? = Keyword.get(opts, :open_only, view in ["reminders"])

    q =
      from b in Block,
        where: b.user_id == ^user_id,
        order_by: [asc: b.due_at, desc: b.updated_at, asc: b.id],
        preload: [:page]

    q =
      if types do
        from b in q, where: b.type in ^types
      else
        q
      end

    q =
      if open_only? do
        from b in q, where: b.checked == false
      else
        q
      end

    q =
      if due_only? do
        # Istanbul calendar day (UTC+3), not UTC midnight — matches ActivitiesLive.
        day = LocalTime.today()

        start_utc =
          DateTime.new!(day, ~T[00:00:00], "Etc/UTC")
          |> DateTime.add(-LocalTime.offset_seconds(), :second)

        stop_utc = DateTime.add(start_utc, 86_400, :second)

        from b in q,
          where: not is_nil(b.due_at) and b.due_at >= ^start_utc and b.due_at < ^stop_utc
      else
        q
      end

    Repo.all(q)
  end

  def create_page(user_id, attrs \\ %{}) do
    title = Map.get(attrs, "title") || Map.get(attrs, :title) || "Yeni sayfa"
    template = Map.get(attrs, "template") || Map.get(attrs, :template)

    Repo.transaction(fn ->
      {:ok, page} =
        Hub.save(user_id, nil, %{
          "kind" => "note",
          "title" => title,
          "body" => "",
          "status" => "open"
        })

      blocks =
        case template do
          nil -> [%{"type" => "paragraph", "attrs" => %{"text" => ""}}]
          slug -> Templates.blocks_for(user_id, slug)
        end

      Enum.with_index(blocks)
      |> Enum.each(fn {spec, idx} ->
        {:ok, _} = insert_block(user_id, page.id, Map.put(spec, "position", idx), sync: false)
      end)

      sync_page_markdown!(user_id, page.id)
      get_page!(user_id, page.id)
    end)
  end

  def insert_block(user_id, page_id, attrs, opts \\ []) do
    _page = get_page!(user_id, page_id)
    type = to_string(Map.get(attrs, "type") || Map.get(attrs, :type) || "paragraph")
    mod = Registry.get!(type)

    with {:ok, block_attrs} <-
           mod.validate_attrs(
             Map.merge(
               mod.default_attrs(),
               stringify_map(Map.get(attrs, "attrs") || Map.get(attrs, :attrs) || %{})
             )
           ) do
      position =
        Map.get(attrs, "position") || Map.get(attrs, :position) || next_position(user_id, page_id)

      %Block{user_id: user_id, page_id: page_id}
      |> Block.changeset(%{
        type: type,
        position: position,
        attrs: block_attrs,
        checked: Map.get(attrs, "checked") || Map.get(attrs, :checked) || false,
        due_at: Map.get(attrs, "due_at") || Map.get(attrs, :due_at),
        legacy_table: Map.get(attrs, "legacy_table") || Map.get(attrs, :legacy_table),
        legacy_id: Map.get(attrs, "legacy_id") || Map.get(attrs, :legacy_id),
        shareable: mod.shareable?()
      })
      |> Repo.insert()
      |> tap(fn
        {:ok, _} ->
          if Keyword.get(opts, :sync, true), do: sync_page_markdown!(user_id, page_id)

        _ ->
          :ok
      end)
    end
  end

  def update_block(user_id, id, attrs) do
    block = get_block!(user_id, id)
    mod = Registry.get!(block.type)

    block_attrs =
      case Map.get(attrs, "attrs") || Map.get(attrs, :attrs) do
        nil -> block.attrs
        incoming -> Map.merge(block.attrs || %{}, stringify_map(incoming))
      end

    with {:ok, validated} <- mod.validate_attrs(block_attrs) do
      block
      |> Block.changeset(%{
        attrs: validated,
        checked: Map.get(attrs, "checked", Map.get(attrs, :checked, block.checked)),
        due_at: Map.get(attrs, "due_at", Map.get(attrs, :due_at, block.due_at)),
        position: Map.get(attrs, "position", Map.get(attrs, :position, block.position)),
        notified_at:
          Map.get(attrs, "notified_at", Map.get(attrs, :notified_at, block.notified_at))
      })
      |> Repo.update()
      |> tap(fn
        {:ok, _} -> sync_page_markdown!(user_id, block.page_id)
        _ -> :ok
      end)
    end
  end

  def toggle_block(user_id, id) do
    block = get_block!(user_id, id)
    checked? = !block.checked
    apply_checked(user_id, block, checked?)
  end

  @doc "Mark a todo complete without toggling (MCP/task_complete)."
  def complete_block(user_id, id) do
    block = get_block!(user_id, id)

    if block.checked do
      {:ok, block}
    else
      apply_checked(user_id, block, true)
    end
  end

  defp apply_checked(user_id, block, checked?) do
    result = update_block(user_id, block.id, %{"checked" => checked?})

    _ =
      cond do
        block.type == "todo" and checked? and block.legacy_table == "reminders" and
            block.legacy_id ->
          EAnyPanel.Reminders.mark_done(user_id, block.legacy_id)

        block.type == "todo" and checked? ->
          case Map.get(block.attrs || %{}, "reminder_id") do
            id when is_integer(id) -> EAnyPanel.Reminders.mark_done(user_id, id)
            id when is_binary(id) -> EAnyPanel.Reminders.mark_done(user_id, id)
            _ -> :ok
          end

        true ->
          :ok
      end

    result
  end

  def delete_block(user_id, id) do
    block = get_block!(user_id, id)

    case Repo.delete(block) do
      {:ok, deleted} ->
        sync_page_markdown!(user_id, block.page_id)
        {:ok, deleted}

      other ->
        other
    end
  end

  def get_block!(user_id, id),
    do: Repo.one!(from b in Block, where: b.id == ^id and b.user_id == ^user_id)

  def page_markdown(user_id, page_id) do
    list_blocks(user_id, page_id)
    |> Enum.map(fn block ->
      Registry.get!(block.type).to_markdown(block)
    end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n\n")
  end

  def sync_page_markdown!(user_id, page_id) do
    md = page_markdown(user_id, page_id)
    page = get_page!(user_id, page_id)

    {:ok, _} =
      Hub.save(user_id, page.id, %{
        "kind" => "note",
        "title" => page.title,
        "body" => md,
        "status" => page.status || "open",
        "pinned" => page.pinned,
        "tags" => page.tags || ""
      })

    :ok
  end

  def ensure_builtins!, do: Templates.seed_builtins!()

  def create_from_template(user_id, slug, title \\ nil) do
    tpl = Templates.get!(user_id, slug)

    case create_page(user_id, %{"title" => title || tpl.title, "template" => slug}) do
      {:ok, page} when slug == "sap-erisim" ->
        Hub.save(user_id, page.id, %{
          "kind" => "note",
          "title" => page.title,
          "tags" => EAnyPanel.Content.CaseTrack.ensure_tag(page.tags),
          "status" => page.status || "open"
        })

      other ->
        other
    end
  end

  def save_page_as_template(user_id, page_id, title) do
    blocks =
      list_blocks(user_id, page_id)
      |> Enum.map(fn b ->
        %{
          "type" => b.type,
          "attrs" => b.attrs || %{},
          "checked" => false,
          "due_at" => nil
        }
      end)

    slug =
      title
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9ğüşıöç]+/u, "-")
      |> String.trim("-")
      |> String.slice(0, 60)

    %Template{user_id: user_id}
    |> Template.changeset(%{
      slug: slug,
      title: title,
      description: "Kayıtlı şablon",
      builtin: false,
      blocks: %{"items" => blocks}
    })
    |> Repo.insert()
  end

  def add_link_block(user_id, attrs) do
    {:ok, page} = ensure_collection_page(user_id, "Bağlantılar", "baglantilar")
    url = attrs["url"] || attrs[:url]
    preview = EAnyPanel.LinkPreview.card(url || "")
    title = attrs["title"] || attrs[:title] || preview[:title] || url

    insert_block(user_id, page.id, %{
      "type" => "link",
      "attrs" => %{
        "url" => url,
        "title" => title,
        "folder" => attrs["folder"] || attrs[:folder] || "",
        "tags" => attrs["tags"] || attrs[:tags] || "",
        "note" => attrs["note"] || attrs[:note] || "",
        "domain" => preview[:domain],
        "image_url" => preview[:image_url],
        "favicon_url" => preview[:favicon_url],
        "description" => preview[:description],
        "accent" => EAnyPanel.LinkPreview.accent_for_card(title, preview[:domain], url),
        "initial" => EAnyPanel.LinkPreview.initial_for_card(title, preview[:domain], url)
      }
    })
  end

  def add_shopping_item(user_id, name, quantity \\ "1", list_title \\ "Alışveriş") do
    {:ok, page} = ensure_collection_page(user_id, list_title, slugify(list_title))

    insert_block(user_id, page.id, %{
      "type" => "checklist_item",
      "attrs" => %{"text" => name, "quantity" => quantity || "1"}
    })
  end

  def add_todo(user_id, title, due_at \\ nil, body \\ "") do
    {:ok, page} = ensure_collection_page(user_id, "Yapılacaklar", "yapilacaklar")

    # Dual-write legacy reminders so Reminders.Scheduler still notifies after
    # the shopping/reminders LiveViews were folded into NOTINGEN.
    reminder_id =
      if due_at do
        case EAnyPanel.Reminders.create(user_id, %{
               "title" => title,
               "body" => body,
               "due_at" => due_at,
               "recurrence" => "none"
             }) do
          {:ok, rem} -> rem.id
          _ -> nil
        end
      end

    insert_block(user_id, page.id, %{
      "type" => "todo",
      "attrs" => %{
        "text" => title,
        "body" => body,
        "recurrence" => "none",
        "reminder_id" => reminder_id
      },
      "due_at" => due_at,
      "legacy_table" => if(reminder_id, do: "reminders", else: nil),
      "legacy_id" => reminder_id
    })
  end

  def add_price_watch(user_id, product) do
    {:ok, page} = ensure_collection_page(user_id, "Fiyatlar", "fiyatlar")

    insert_block(user_id, page.id, %{
      "type" => "price_watch",
      "attrs" => %{
        "url" => product.url,
        "title" => product.title,
        "target_price" => decimal_to_str(product.target_price),
        "currency" => product.currency,
        "last_price" => decimal_to_str(product.last_price),
        "tracked_product_id" => product.id
      },
      "legacy_table" => "tracked_products",
      "legacy_id" => product.id
    })
  end

  def ensure_collection_page(user_id, title, external_key) do
    external_id = "collection:#{external_key}"

    case Repo.one(
           from e in HubEntry,
             where: e.user_id == ^user_id and e.external_id == ^external_id,
             limit: 1
         ) do
      %HubEntry{} = page ->
        {:ok, page}

      nil ->
        Hub.save(user_id, nil, %{
          "kind" => "note",
          "title" => title,
          "body" => "",
          "status" => "open",
          "external_id" => external_id,
          "tags" => "koleksiyon"
        })
    end
  end

  @doc """
  Pages that own `link` blocks whose encrypted attrs match `query`
  (title/url/tags/note/folder). Used by card_search for Bağlantılar VPN entries.
  """
  def search_link_pages(user_id, query) when is_binary(query) do
    needle = query |> String.trim() |> String.downcase()

    if needle == "" do
      []
    else
      from(b in Block,
        where: b.user_id == ^user_id and b.type == "link",
        preload: [:page]
      )
      |> Repo.all()
      |> Enum.filter(fn block ->
        attrs = block.attrs || %{}

        haystack =
          [
            Map.get(attrs, "title"),
            Map.get(attrs, "url"),
            Map.get(attrs, "tags"),
            Map.get(attrs, "note"),
            Map.get(attrs, "folder"),
            Map.get(attrs, "domain")
          ]
          |> Enum.map(&to_string/1)
          |> Enum.join(" ")
          |> String.downcase()

        String.contains?(haystack, needle)
      end)
      |> Enum.map(& &1.page)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq_by(& &1.id)
    end
  end

  def search_link_pages(_user_id, _), do: []

  defp next_position(user_id, page_id) do
    Repo.one(
      from b in Block,
        where: b.user_id == ^user_id and b.page_id == ^page_id,
        select: coalesce(max(b.position), -1)
    )
    |> Kernel.+(1)
  end

  defp stringify_map(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp slugify(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9ğüşıöç]+/u, "-")
    |> String.trim("-")
  end

  defp decimal_to_str(nil), do: nil
  defp decimal_to_str(%Decimal{} = d), do: Decimal.to_string(d)
  defp decimal_to_str(other), do: to_string(other)
end
