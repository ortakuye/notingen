defmodule EAnyPanel.Cards do
  @moduledoc """
  Universal Card facade over hub note pages + content blocks.

  A Card is `hub_entries` (kind=note). Block types express Capabilities.
  Prefer this module from MCP/API so callers stay provider-agnostic.
  """

  alias EAnyPanel.{Content, Hub, Privacy}
  alias EAnyPanel.Audit
  alias EAnyPanel.Providers

  def create(user_id, attrs, meta \\ %{}) do
    title = Map.get(attrs, "title") || Map.get(attrs, :title) || "Untitled"
    body = Map.get(attrs, "body") || Map.get(attrs, :body) || ""
    tags = merge_tags(Map.get(attrs, "tags") || Map.get(attrs, :tags) || "", title, body)

    with {:ok, page} <- Content.create_page(user_id, %{"title" => title, "tags" => tags}),
         {:ok, page} <- persist_note(user_id, page, title, body, tags) do
      Audit.log(user_id, "card_create", "card", page.id, meta, %{title: page.title})
      {:ok, card_json(user_id, page)}
    end
  end

  @doc "Hub notes shown in Notlar. Optional `:q` and `:tag` filters."
  def list(user_id, opts \\ []) do
    q = opts |> Keyword.get(:q, "") |> to_string()
    tag = opts |> Keyword.get(:tag, "") |> to_string() |> String.trim_leading("#")

    user_id
    |> Hub.list("note", q, "")
    |> filter_tag(tag)
    |> Enum.map(&card_summary(user_id, &1))
  end

  @doc "Unique hashtags/tags used on the owner's hub notes."
  def hashtags(user_id) do
    tags =
      user_id
      |> Hub.list("note", "", "")
      |> Enum.flat_map(&split_tags(&1.tags))
      |> Enum.uniq_by(&String.downcase/1)
      |> Enum.sort_by(&String.downcase/1)

    {:ok, %{items: tags, count: length(tags)}}
  end

  def read(user_id, id) do
    page = Content.get_page!(user_id, id)
    {:ok, card_json(user_id, page)}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  def update(user_id, id, attrs, meta \\ %{}) do
    page = Content.get_page!(user_id, id)

    title = Map.get(attrs, "title") || Map.get(attrs, :title) || page.title
    body = Map.get(attrs, "body") || Map.get(attrs, :body)
    incoming_tags = Map.get(attrs, "tags") || Map.get(attrs, :tags)
    tags = merge_tags(incoming_tags || page.tags || "", title, body || page.body || "")

    params =
      %{}
      |> maybe_put("title", Map.get(attrs, "title") || Map.get(attrs, :title))
      |> maybe_put("body", body)
      |> Map.put("tags", tags)

    case Hub.save(user_id, page.id, Map.merge(%{"kind" => "note"}, params)) do
      {:ok, page} ->
        Audit.log(user_id, "card_update", "card", page.id, meta, %{fields: Map.keys(params)})
        {:ok, card_json(user_id, page)}

      error ->
        error
    end
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  def delete(user_id, id, meta \\ %{}) do
    page = Content.get_page!(user_id, id)
    {:ok, _} = Hub.delete(user_id, page.id)
    Audit.log(user_id, "card_delete", "card", id, meta, %{})
    :ok
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  def search(user_id, query, _opts \\ []) do
    q = query || ""

    # Notes + hub links + content link blocks (Bağlantılar / VPN titles in attrs).
    (Hub.list(user_id, "note", q, "") ++
       Hub.list(user_id, "link", q, "") ++ Content.search_link_pages(user_id, q))
    |> Enum.uniq_by(& &1.id)
    |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})
    |> Enum.map(&card_json(user_id, &1))
  end

  def capabilities_on(user_id, card_id) do
    Content.list_blocks(user_id, card_id)
    |> Enum.map(& &1.type)
    |> Enum.uniq()
    |> Enum.map(&EAnyPanel.Cards.Capability.from_block_type/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  def card_json(user_id, page) do
    caps = capabilities_on(user_id, page.id)
    provider = Providers.for_capability(user_id, "note")

    %{
      id: page.id,
      title: page.title,
      body: page.body,
      tags: page.tags,
      hashtags: split_tags(page.tags),
      visibility: page.visibility || "private",
      capabilities: caps,
      provider: provider.id,
      source_of_truth: "native",
      open_url: "/admin/notingen/n/#{page.id}",
      updated_at: page.updated_at
    }
  end

  def card_summary(user_id, page) do
    page
    |> then(&card_json(user_id, &1))
    |> Map.drop([:body, :capabilities])
  end

  def shareable?(user_id, card_id) do
    Content.list_blocks(user_id, card_id)
    |> Enum.any?(&Privacy.never_shareable?/1)
    |> Kernel.not()
  end

  defp persist_note(user_id, page, title, body, tags) do
    Hub.save(user_id, page.id, %{
      "kind" => "note",
      "title" => title,
      "body" => body,
      "tags" => tags,
      "status" => page.status || "open"
    })
  end

  defp maybe_put(map, _k, nil), do: map
  defp maybe_put(map, k, v), do: Map.put(map, k, v)

  defp merge_tags(explicit, title, body) do
    (split_tags(explicit) ++ extract_hashtags(title) ++ extract_hashtags(body))
    |> Enum.uniq_by(&String.downcase/1)
    |> Enum.join(", ")
  end

  defp extract_hashtags(text) when is_binary(text) do
    ~r/#([\p{L}\p{N}_-]+)/u
    |> Regex.scan(text)
    |> Enum.map(fn [_, tag] -> tag end)
  end

  defp extract_hashtags(_), do: []

  defp split_tags(nil), do: []
  defp split_tags(""), do: []

  defp split_tags(tags) when is_binary(tags) do
    tags
    |> String.split(~r/[,#\s]+/, trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp split_tags(tags) when is_list(tags), do: Enum.flat_map(tags, &split_tags(to_string(&1)))
  defp split_tags(_), do: []

  defp filter_tag(notes, ""), do: notes

  defp filter_tag(notes, tag) do
    needle = String.downcase(tag)

    Enum.filter(notes, fn note ->
      Enum.any?(split_tags(note.tags), &(String.downcase(&1) == needle))
    end)
  end
end
