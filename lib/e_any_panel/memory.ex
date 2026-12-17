defmodule EAnyPanel.Memory do
  @moduledoc """
  Provider-independent AI memory. Sensitive vault secrets must never be stored here.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Memory.Item

  def save(user_id, attrs, meta \\ %{}) do
    attrs = stringify(attrs)
    body = String.trim(attrs["body"] || attrs["text"] || "")
    sensitivity = attrs["sensitivity"] || "personal"

    if body == "" do
      {:error, :empty}
    else
      if looks_like_secret?(body) do
        {:error, :refused_secret}
      else
        %Item{user_id: user_id}
        |> Item.changeset(%{
          "body" => body,
          "sensitivity" => sensitivity,
          "source" => attrs["source"] || meta["tool"] || "mcp",
          "tags" => attrs["tags"] || "",
          "project" => attrs["project"] || ""
        })
        |> Repo.insert()
      end
    end
  end

  def recall(user_id, query, opts \\ %{}) do
    limit = Map.get(opts, "limit", 20) |> to_int(20)
    q = String.trim(to_string(query || ""))

    base =
      from i in Item,
        where: i.user_id == ^user_id and i.sensitivity != "sensitive",
        order_by: [desc: i.inserted_at],
        limit: ^limit

    base =
      if q == "" do
        base
      else
        like = "%" <> String.replace(q, "%", "\\%") <> "%"

        from i in base,
          where: ilike(i.body, ^like) or ilike(i.tags, ^like) or ilike(i.project, ^like)
      end

    Repo.all(base)
  end

  def to_public(%Item{} = item) do
    %{
      id: item.id,
      body: item.body,
      sensitivity: item.sensitivity,
      source: item.source,
      tags: item.tags,
      project: item.project,
      inserted_at: item.inserted_at
    }
  end

  defp looks_like_secret?(body) do
    Regex.match?(~r/(password|parola|secret|api[_-]?key|token)\s*[:=]/i, body) or
      Regex.match?(~r/\b[A-Za-z0-9\/+]{40,}\b/, body)
  end

  defp stringify(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
  end

  defp to_int(v, _) when is_integer(v), do: v

  defp to_int(v, default) when is_binary(v) do
    case Integer.parse(v) do
      {i, _} -> i
      _ -> default
    end
  end

  defp to_int(_, default), do: default
end
