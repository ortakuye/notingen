defmodule EAnyPanel.Sources.Youtube do
  @moduledoc """
  Public YouTube channel feeds. Official feed:
  https://www.youtube.com/feeds/videos.xml?channel_id=CHANNEL_ID
  No API key. A pasted channel link is resolved to a channel id.
  """

  alias EAnyPanel.Sources.Fetch

  def feed_url(channel_id) when is_binary(channel_id) do
    "https://www.youtube.com/feeds/videos.xml?channel_id=#{channel_id}"
  end

  def resolve(input) when is_binary(input) do
    text = String.trim(input)

    cond do
      match = Regex.run(~r/(UC[\w-]{20,})/, text) ->
        {:ok, hd(tl(match))}

      String.contains?(text, "youtube.com") or String.contains?(text, "youtu.be") ->
        resolve_from_page(text)

      true ->
        {:error, :invalid_channel}
    end
  end

  def resolve(_), do: {:error, :invalid_channel}

  defp resolve_from_page(url) do
    url = if String.starts_with?(url, "http"), do: url, else: "https://" <> url

    case Fetch.get(url) do
      {:ok, html} ->
        case Regex.run(~r/channel_id=(UC[\w-]{20,})/, html) ||
               Regex.run(~r/"channelId":"(UC[\w-]{20,})"/, html) ||
               Regex.run(~r/itemprop="identifier" content="(UC[\w-]{20,})"/, html) do
          [_, id] -> {:ok, id}
          _ -> {:error, :channel_not_found}
        end

      _ ->
        {:error, :channel_not_found}
    end
  end
end
