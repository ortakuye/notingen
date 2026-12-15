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
    tags = Map.get(attrs, "tags") || Map.get(attrs, :tags) || ""

    with {:ok, page} <- Content.create_page(user_id, %{"title" => title, "tags" => tags}),
         {:ok, page} <- maybe_body(user_id, page, body) do
      Audit.log(user_id, "card_create", "card", page.id, meta, %{title: page.title})
      {:ok, card_json(user_id, page)}
    end
  end

  def read(user_id, id) do
    page = Content.get_page!(user_id, id)
    {:ok, card_json(user_id, page)}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  def update(user_id, id, attrs, meta \\ %{}) do
    page = Content.get_page!(user_id, id)

    params =
      %{}
      |> maybe_put("title", Map.get(attrs, "title") || Map.get(attrs, :title))
      |> maybe_put("body", Map.get(attrs, "body") || Map.get(attrs, :body))
      |> maybe_put("tags", Map.get(attrs, "tags") || Map.get(attrs, :tags))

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
      visibility: page.visibility || "private",
      capabilities: caps,
      provider: provider.id,
      source_of_truth: "native",
      updated_at: page.updated_at
    }
  end

  def shareable?(user_id, card_id) do
    Content.list_blocks(user_id, card_id)
    |> Enum.any?(&Privacy.never_shareable?/1)
    |> Kernel.not()
  end

  defp maybe_body(_user_id, page, ""), do: {:ok, page}

  defp maybe_body(user_id, page, body) do
    Hub.save(user_id, page.id, %{
      "kind" => "note",
      "title" => page.title,
      "body" => body,
      "tags" => page.tags || ""
    })
  end

  defp maybe_put(map, _k, nil), do: map
  defp maybe_put(map, k, v), do: Map.put(map, k, v)
end
