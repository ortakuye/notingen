defmodule EAnyPanel.Content.CaseTrack do
  @moduledoc """
  SAP access / support tracking helpers for a normal hub note.

  The note body stays the source of truth. This module only reads headings
  and checklist lines. It never stores passwords, tokens, or activation links.
  """

  @tag "sap-erisim"
  @secret_query ~w(password passwd pwd token access_token refresh_token activation activate secret key auth)

  def tag, do: @tag

  def tracked?(%{tags: tags, body: body}) do
    Enum.member?(tag_list(tags), @tag) or template_body?(body)
  end

  def tracked?(_), do: false

  def pending_step(body) when is_binary(body) do
    body
    |> String.split("\n")
    |> Enum.find_value(fn line ->
      case Regex.run(~r/^\s*[-*]\s+\[\s\]\s+(.+)$/u, line) do
        [_, text] ->
          text = String.trim(text)
          if text == "", do: nil, else: text

        _ ->
          nil
      end
    end)
  end

  def pending_step(_), do: nil

  def last_history(body) when is_binary(body) do
    headings = ["tarihce", "tarihçe", "history"]

    from_section =
      body
      |> section_lines(headings)
      |> Enum.map(&strip_list_marker/1)
      |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "#")))
      |> List.last()

    from_section || inline_value(body, headings)
  end

  def last_history(_), do: nil

  def fee_decision(body) when is_binary(body) do
    headings = ["ucret / karar", "ücret / karar", "fee / decision", "ucret", "ücret"]

    from_section =
      body
      |> section_lines(headings)
      |> Enum.map(&strip_list_marker/1)
      |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "#") or placeholder?(&1)))
      |> List.first()

    from_section || inline_value(body, headings)
  end

  def fee_decision(_), do: nil

  def source_from_body(body) when is_binary(body) do
    case Regex.run(~r/https?:\/\/[^\s\)\]\>\"\']+/i, body) do
      [url | _] ->
        cleaned = String.trim_trailing(url, ".")

        case normalize_source_url(cleaned) do
          {:ok, safe} -> safe
          {:error, _} -> nil
        end

      _ ->
        nil
    end
  end

  def source_from_body(_), do: nil

  def normalize_source_url(nil), do: {:ok, nil}

  def normalize_source_url(url) when is_binary(url) do
    trimmed = String.trim(url)

    cond do
      trimmed == "" ->
        {:ok, nil}

      true ->
        uri = URI.parse(trimmed)

        cond do
          uri.scheme not in ["http", "https"] or not is_binary(uri.host) ->
            {:error, :invalid_url}

          is_binary(uri.userinfo) and uri.userinfo != "" ->
            {:error, :secret_url}

          secret_query?(uri.query) ->
            {:error, :secret_url}

          true ->
            {:ok, trimmed}
        end
    end
  end

  def normalize_source_url(_), do: {:error, :invalid_url}

  def ensure_tag(tags) do
    list = tag_list(tags)

    if @tag in list do
      Enum.join(list, ", ")
    else
      Enum.join(list ++ [@tag], ", ")
    end
  end

  defp template_body?(body) when is_binary(body) do
    down = String.downcase(body)
    String.contains?(down, "sap erişim") or String.contains?(down, "sap access")
  end

  defp template_body?(_), do: false

  defp tag_list(nil), do: []
  defp tag_list(""), do: []

  defp tag_list(tags) when is_binary(tags) do
    tags
    |> String.split(~r/[,#]+/, trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&String.downcase/1)
  end

  defp tag_list(_), do: []

  defp section_lines(body, headings) do
    lines = String.split(body, "\n")

    {_, collected, _} =
      Enum.reduce(lines, {false, [], false}, fn line, {inside, acc, done} ->
        trimmed = String.trim(line)
        heading? = String.starts_with?(trimmed, "#")
        key = heading_key(trimmed)

        cond do
          done ->
            {inside, acc, done}

          heading? and key in headings ->
            {true, acc, false}

          inside and heading? ->
            {false, acc, true}

          inside ->
            {true, acc ++ [trimmed], false}

          true ->
            {false, acc, false}
        end
      end)

    collected
  end

  defp heading_key(line) do
    line
    |> String.replace(~r/^#+\s*/, "")
    |> String.downcase()
    |> String.trim()
  end

  defp strip_list_marker(text) do
    text
    |> String.trim()
    |> String.replace(~r/^[-*]\s+/, "")
    |> String.trim()
  end

  defp inline_value(body, keys) do
    body
    |> String.split("\n")
    |> Enum.find_value(fn line ->
      trimmed = String.trim(line)

      Enum.find_value(keys, fn key ->
        prefix = key <> ":"

        if String.starts_with?(String.downcase(trimmed), prefix) do
          value =
            trimmed
            |> String.slice(String.length(prefix)..-1//1)
            |> String.trim()

          if value == "" or placeholder?(value), do: nil, else: value
        end
      end)
    end)
  end

  defp placeholder?(text) do
    String.starts_with?(text, "(") or String.starts_with?(text, "（")
  end

  defp secret_query?(nil), do: false
  defp secret_query?(""), do: false

  defp secret_query?(query) when is_binary(query) do
    query
    |> URI.decode_query()
    |> Map.keys()
    |> Enum.map(&String.downcase/1)
    |> Enum.any?(fn key ->
      Enum.any?(@secret_query, &String.contains?(key, &1))
    end)
  rescue
    _ -> true
  end
end
