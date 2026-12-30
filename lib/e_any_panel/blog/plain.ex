defmodule EAnyPanel.Blog.Plain do
  @moduledoc """
  Plain text and Markdown for public blogs. Same published snapshot as the
  HTML page. Control characters are stripped so a terminal cannot be driven
  by note text.
  """

  def home(site, listing, opts \\ []) do
    format = Keyword.get(opts, :format, :text)
    origin = Keyword.get(opts, :origin, "")

    lines = [
      clean(site.display_name),
      clean(site.bio),
      links(site),
      "",
      if(format == :markdown, do: "## Yazılar", else: "Yazılar"),
      ""
    ]

    posts =
      Enum.flat_map(listing.posts, fn post ->
        href = origin <> "/" <> site.handle <> "/" <> post.slug

        [
          if(format == :markdown, do: "### " <> clean(EAnyPanel.Blog.Html.clean_public_title(post.title)), else: clean(EAnyPanel.Blog.Html.clean_public_title(post.title))),
          clean(date(post.published_at)),
          clean(EAnyPanel.Blog.Html.excerpt(post.excerpt || "", [])),
          href,
          ""
        ]
      end)

    (lines ++ posts)
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n")
    |> Kernel.<>("\n")
  end

  def post(site, post, opts \\ []) do
    format = Keyword.get(opts, :format, :text)
    origin = Keyword.get(opts, :origin, "")
    href = origin <> "/" <> site.handle <> "/" <> post.slug

    title =
      if format == :markdown, do: "# " <> clean(EAnyPanel.Blog.Html.clean_public_title(post.title)), else: clean(EAnyPanel.Blog.Html.clean_public_title(post.title))

    media =
      post
      |> media_lines(site, origin)
      |> Enum.join("\n")

    [
      title,
      clean(site.display_name) <> " · " <> clean(date(post.published_at)),
      href,
      "",
      clean(
        EAnyPanel.Blog.Html.strip_media_markup(
          EAnyPanel.Blog.Html.strip_mark_syntax(EAnyPanel.Blog.Html.strip_drawing_tokens(EAnyPanel.Blog.Html.public_markdown(EAnyPanel.Blog.Html.drop_repeated_title(post.body_text || "", post.title))))
        )
      ),
      media,
      ""
    ]
    |> Enum.join("\n")
  end

  def clean(nil), do: ""

  def clean(text) when is_binary(text) do
    text
    |> String.replace(~r/\e\[[0-9;?]*[ -\/]*[@-~]/, "")
    |> String.replace(~r/\e\][^\a\e]*(?:\a|\e\\)/, "")
    |> String.replace(~r/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/, "")
    |> String.trim()
  end

  def clean(other), do: other |> to_string() |> clean()

  defp links(site) do
    case EAnyPanel.Blog.parse_links(site.links) do
      [] -> nil
      urls -> Enum.map_join(urls, "\n", &clean/1)
    end
  end

  defp media_lines(post, site, origin) do
    items =
      case post.media do
        %{"items" => items} when is_list(items) -> items
        _ -> []
      end

    Enum.map(items, fn item ->
      label = clean(item["caption"] || item["filename"] || item["kind"] || "medya")
      label <> " " <> origin <> "/" <> site.handle <> "/m/" <> to_string(item["token"])
    end)
  end

  defp date(%DateTime{} = dt), do: Calendar.strftime(dt, "%d.%m.%Y")
  defp date(_), do: ""
end
