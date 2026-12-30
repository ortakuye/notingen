defmodule EAnyPanel.Blog.Html do
  @moduledoc """
  Turns a note snapshot into safe public HTML. Raw HTML is escaped by the
  Markdown renderer. Embeds are allowlisted and rendered as tap-to-play cards.
  """

  alias EAnyPanel.Documents.Markdown
  alias EAnyPanel.SkillPath.Youtube

  def render(body, media_tokens \\ [])

  def render(body, media_tokens) when is_binary(body) do
    body
    |> Markdown.to_html()
    |> rewrite_media(media_tokens)
    |> rewrite_embeds()
  end

  def render(_, _), do: ""

  def excerpt(text, media) do
    plain =
      text
      |> to_string()
      |> String.replace(~r/[#>*`\[\]]/, " ")
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    cond do
      plain != "" -> String.slice(plain, 0, 180)
      media != [] -> media_excerpt(media)
      true -> ""
    end
  end

  def plain(text) do
    text
    |> to_string()
    |> String.replace(~r/<[^>]+>/, " ")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp media_excerpt(media) do
    kinds = media |> Enum.map(& &1["kind"]) |> Enum.uniq()

    cond do
      kinds == ["photo"] and length(media) > 1 -> "Fotoğraf galerisi"
      kinds == ["photo"] -> "Fotoğraf"
      "video" in kinds -> "Video"
      "audio" in kinds -> "Ses"
      true -> "Dosya"
    end
  end

  defp rewrite_media(html, tokens) do
    Enum.reduce(tokens, html, fn token, acc ->
      String.replace(acc, "notingen-media:#{token}", "/media-placeholder/#{token}")
    end)
  end

  defp rewrite_embeds(html) do
    Regex.replace(~r/https?:\/\/[^\s<"]+/i, html, fn url ->
      case embed_for(url) do
        nil -> url
        card -> card
      end
    end)
  end

  def embed_for(url) when is_binary(url) do
    cond do
      id = Youtube.id(url) ->
        youtube_card(id)

      vimeo = vimeo_id(url) ->
        vimeo_card(vimeo)

      true ->
        nil
    end
  end

  def embed_for(_), do: nil

  def youtube_card(id) do
    thumb = "https://img.youtube.com/vi/#{id}/hqdefault.jpg"
    embed = Youtube.embed_url(id)

    ~s(<figure class="blog-embed" data-embed="youtube"><button type="button" class="blog-embed-play" data-embed-src="#{embed}" aria-label="Videoyu oynat"><img src="#{thumb}" alt="" loading="lazy" width="480" height="360"><span>Oynat</span></button></figure>)
  end

  def vimeo_card(id) do
    embed = "https://player.vimeo.com/video/#{id}"

    ~s(<figure class="blog-embed" data-embed="vimeo"><button type="button" class="blog-embed-play" data-embed-src="#{embed}" aria-label="Videoyu oynat"><span>Vimeo videosunu oynat</span></button></figure>)
  end

  defp vimeo_id(url) do
    case Regex.run(~r/^https?:\/\/(?:www\.)?vimeo\.com\/(\d+)/i, url) do
      [_, id] -> id
      _ -> nil
    end
  end
end
