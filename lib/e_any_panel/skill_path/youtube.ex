defmodule EAnyPanel.SkillPath.Youtube do
  @moduledoc "Allow-list YouTube and YouTube Shorts URLs. Other hosts are rejected."

  @hosts ~w(
    youtube.com
    www.youtube.com
    m.youtube.com
    youtu.be
    www.youtu.be
    youtube-nocookie.com
    www.youtube-nocookie.com
  )

  def parse(url) when is_binary(url) do
    trimmed = String.trim(url)

    cond do
      trimmed == "" ->
        {:error, :blank}

      String.match?(trimmed, ~r/^[A-Za-z0-9_-]{11}$/) ->
        {:ok, %{id: trimmed, url: watch_url(trimmed)}}

      true ->
        parse_uri(trimmed)
    end
  end

  def parse(_), do: {:error, :invalid_url}

  def id(url) do
    case parse(url) do
      {:ok, %{id: id}} -> id
      _ -> nil
    end
  end

  def watch_url(id) when is_binary(id), do: "https://www.youtube.com/watch?v=#{id}"

  def embed_url(id) when is_binary(id), do: "https://www.youtube-nocookie.com/embed/#{id}"

  defp parse_uri(url) do
    uri = URI.parse(url)
    host = uri.host && String.downcase(uri.host)
    scheme = uri.scheme && String.downcase(uri.scheme)

    cond do
      scheme not in ["http", "https"] ->
        {:error, :invalid_url}

      host not in @hosts ->
        {:error, :invalid_url}

      true ->
        case extract_id(uri) do
          id when is_binary(id) -> {:ok, %{id: id, url: watch_url(id)}}
          _ -> {:error, :invalid_url}
        end
    end
  end

  defp extract_id(%URI{host: host, path: path, query: query}) do
    host = host && String.downcase(host)
    path = path || ""

    cond do
      host in ["youtu.be", "www.youtu.be"] ->
        path |> String.trim_leading("/") |> String.split("/") |> List.first() |> valid_id()

      true ->
        query_id(query) || path_id(path)
    end
  end

  defp query_id(nil), do: nil

  defp query_id(query) do
    query
    |> URI.decode_query()
    |> Map.get("v")
    |> valid_id()
  end

  defp path_id(path) do
    case Regex.run(~r/(?:embed|shorts|v|live)\/([A-Za-z0-9_-]{11})/, path) do
      [_, id] -> id
      _ -> nil
    end
  end

  defp valid_id(id) when is_binary(id) do
    if String.match?(id, ~r/^[A-Za-z0-9_-]{11}$/), do: id, else: nil
  end

  defp valid_id(_), do: nil
end
