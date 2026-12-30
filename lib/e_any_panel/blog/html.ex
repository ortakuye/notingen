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
    |> public_markdown()
    |> strip_gallery_markdown(media_tokens)
    |> Markdown.to_html()
    |> rewrite_media(media_tokens)
    |> rewrite_embeds()
  end

  def public_markdown(body) when is_binary(body) do
    body
    |> String.replace(~r/\n?:::notingen-kenar\n.*?\n:::\n?/s, "\n")
    |> String.replace(~r/\[\[kenar:[^\]]+\]\](.*?)\[\[\/kenar\]\]/s, "\\1")
    |> String.replace(~r/```notingen-cizim\n.*?\n```/s, "")
  end

  def public_markdown(_), do: ""

  def render(_, _), do: ""

  def excerpt(text, media) do
    plain =
      text
      |> public_markdown()
      |> strip_media_markup()
      |> String.replace(~r/[#>*`\[\]]/, " ")
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    cond do
      plain != "" -> clip_words(plain, 180)
      media != [] -> media_excerpt(media)
      true -> ""
    end
  end

  defp clip_words(text, max) do
    if String.length(text) <= max do
      text
    else
      cut = String.slice(text, 0, max)
      trimmed = String.replace(cut, ~r/\s+\S*$/, "")
      if trimmed == "", do: cut, else: trimmed
    end
  end

  def plain(text) do
    text
    |> to_string()
    |> strip_media_markup()
    |> String.replace(~r/<[^>]+>/, " ")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  def strip_media_markup(text) do
    text
    |> to_string()
    |> String.replace(~r/!\[[^\]]*\]\(notingen-media:[^)]+\)/, " ")
    |> String.replace(~r/!\[[^\]]*\]\(\/media-placeholder\/[^)]+\)/, " ")
    |> String.replace(~r/notingen-media:[A-Za-z0-9_-]+/, " ")
  end

  def scrub_public_html(html, gallery_tokens) do
    html = html || ""

    html =
      Enum.reduce(gallery_tokens, html, fn token, acc ->
        escaped = Regex.escape(token)

        acc
        |> String.replace(~r/!\[[^\]]*\]\(notingen-media:#{escaped}\)/, "")
        |> String.replace(~r/!\[[^\]]*\]\(\/media-placeholder\/#{escaped}\)/, "")
      end)

    Regex.replace(~r/!\[([^\]]*)\]\(notingen-media:([A-Za-z0-9_-]+)\)/, html, fn _, alt, token ->
      ~s(<img src="/media-placeholder/#{token}" alt="#{alt}" loading="lazy">)
    end)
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

  defp strip_gallery_markdown(body, tokens) do
    Enum.reduce(tokens, body || "", fn token, acc ->
      String.replace(acc, ~r/!\[[^\]]*\]\(notingen-media:#{Regex.escape(token)}\)/, "")
    end)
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
