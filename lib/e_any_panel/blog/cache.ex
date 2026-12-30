defmodule EAnyPanel.Blog.Cache do
  @moduledoc """
  Public page cache. Keys include the site cache revision so unpublish,
  takedown and profile edits invalidate immediately.
  """

  @table :notingen_blog_cache

  def start do
    case :ets.whereis(@table) do
      :undefined ->
        :ets.new(@table, [:named_table, :public, :set, read_concurrency: true])
        :ok

      _ ->
        :ok
    end
  end

  def get(key) do
    start()

    case :ets.lookup(@table, key) do
      [{^key, value}] -> {:ok, value}
      _ -> :miss
    end
  end

  def put(key, value) do
    start()
    :ets.insert(@table, {key, value})
    value
  end

  def drop_site(site_id) do
    start()

    :ets.tab2list(@table)
    |> Enum.each(fn
      {{:site, ^site_id, _rev, _part}, _} = row -> :ets.delete(@table, elem(row, 0))
      _ -> :ok
    end)

    :ok
  end
end
