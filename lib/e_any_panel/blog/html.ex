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
    |> restore_drawing_svgs()
    |> rewrite_media(media_tokens)
    |> rewrite_embeds()
  end

  def public_markdown(body) when is_binary(body) do
    body
    |> unescape_marks()
    |> String.replace(~r/:::notingen-kenar.*?:::/s, "")
    |> String.replace(~r/\[\[kenar:[^\]]+\]\](.*?)\[\[\/kenar\]\]/s, "\\1")
    |> replace_drawings_with_tokens()
  end

  def public_markdown(_), do: ""

  def render(_, _), do: ""


  defp replace_drawings_with_tokens(body) do
    body =
      Regex.replace(~r/```notingen-cizim\s*(.*?)```/s, body, fn _all, json ->
        "NOTINGENDRAWING" <> Base.encode64(String.trim(json)) <> "ENDDRAWING"
      end)

    Regex.replace(~r/`notingen-cizim\s*([^`]*)`/, body, fn _all, json ->
      "NOTINGENDRAWING" <> Base.encode64(String.trim(json)) <> "ENDDRAWING"
    end)
  end

  defp restore_drawing_svgs(html) do
    Regex.replace(~r/NOTINGENDRAWING([A-Za-z0-9+\/=]+)ENDDRAWING/, html, fn _all, b64 ->
      case Base.decode64(b64) do
        {:ok, json} ->
          case Jason.decode(json) do
            {:ok, strokes} when is_list(strokes) -> svg_for(strokes)
            _ -> ""
          end
        _ -> ""
      end
    end)
  end

  defp drawing_to_svg(body) do
    Regex.replace(~r/```notingen-cizim\s*(.*?)```/s, body, fn _all, json ->
      case Jason.decode(String.trim(json)) do
        {:ok, strokes} when is_list(strokes) -> "\n\n" <> svg_for(strokes) <> "\n\n"
        _ -> ""
      end
    end)
  end

  defp svg_for(strokes) do
    paths =
      Enum.map_join(strokes, "", fn stroke ->
        pts = stroke["p"] || []
        {d, _, _} =
          Enum.reduce(pts, {"", 0, 0}, fn pt, {d, x, y} ->
            [dx, dy | _] = pt ++ [0, 0]
            x = x + dx
            y = y + dy
            cmd = if d == "", do: "M", else: "L"
            {d <> "#{cmd}#{x} #{y} ", x, y}
          end)
        width = stroke["s"] || 3
        ~s(<path d="#{String.trim(d)}" fill="none" stroke="currentColor" stroke-width="#{width}" stroke-linecap="round" stroke-linejoin="round"/>)
      end)

    ~s(<svg class="note-drawing" viewBox="0 0 640 240" role="img" aria-label="Çizim" xmlns="http://www.w3.org/2000/svg">#{paths}</svg>)
  end


  def clean_public_title(title) do
    title
    |> to_string()
    |> unescape_marks()
    |> String.replace(~r/\[\[kenar:[^\]]+\]\]/, "")
    |> String.replace("[[/kenar]]", "")
    |> String.replace(~r/:::notingen-kenar.*?:::/s, "")
    |> strip_mark_syntax()
    |> strip_drawing_tokens()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  def unescape_marks(body) when is_binary(body) do
    Regex.replace(~r/\\(==|\+\+|`|\[|\])/, body, "\\1")
  end

  def unescape_marks(_), do: ""

  def strip_mark_syntax(body) do
    body
    |> String.replace(~r/==\{?(sari|yesil|mavi|pembe)\}?/, "")
    |> String.replace("==", "")
    |> String.replace(~r/\+\+~?/, "")
    |> String.replace(~r/\{(sari|yesil|mavi|pembe)\}/, "")
  end

  def drop_repeated_title(body, title) when is_binary(body) do
    title = title |> to_string() |> clean_public_title()

    if title == "" do
      body
    else
      lines = String.split(body, "\n")
      {blank, rest} = Enum.split_while(lines, &(String.trim(&1) == ""))

      case rest do
        [first | tail] ->
          plain = first |> String.replace(~r/^#+\s*/, "") |> clean_public_title()

          if String.downcase(plain) == String.downcase(title) do
            Enum.join(blank ++ tail, "\n")
          else
            body
          end

        [] ->
          body
      end
    end
  end

  def drop_repeated_title(body, _), do: body

  def drop_repeated_title_html(html, title) when is_binary(html) do
    title = title |> to_string() |> String.trim()

    if title == "" do
      html
    else
      Regex.replace(~r/^\s*<(p|h[1-6])>(.*?)<\/\1>/s, html, fn all, _tag, inner ->
        text = inner |> String.replace(~r/<[^>]+>/, "") |> String.trim()
        if String.downcase(text) == String.downcase(title), do: "", else: all
      end)
    end
  end

  def drop_repeated_title_html(html, _), do: html

  def strip_drawing_tokens(text) when is_binary(text) do
    text
    |> String.replace(~r/NOTINGENDRAWING[A-Za-z0-9+\/=]*ENDDRAWING/, " ")
    |> String.replace(~r/```notingen-cizim[\s\S]*?```/, " ")
    |> String.replace(~r/`+notingen-cizim[^`]*`*/, " ")
    |> String.replace(~r/notingen-cizim\s*\[.*?\]/s, " ")
  end

  def strip_drawing_tokens(_), do: ""

  def excerpt(text, media) do
    plain =
      text
      |> public_markdown()
      |> strip_drawing_tokens()
      |> strip_mark_syntax()
      |> strip_media_markup()
      |> String.replace(~r/==\{?(sari|yesil|mavi|pembe)\}?/, " ")
      |> String.replace("==", " ")
      |> String.replace(~r/\+\+~?/, " ")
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
