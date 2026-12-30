defmodule EAnyPanelWeb.BlogHTML do
  use EAnyPanelWeb, :html

  embed_templates "blog_html/*"

  def media_items(post) do
    case post.media do
      %{"items" => items} when is_list(items) -> items
      _ -> []
    end
  end

  def media_src(_site, token, :subdomain), do: "/m/#{token}"
  def media_src(site, token, _), do: "/#{site.handle}/m/#{token}"

  def post_href(_site, post, :subdomain), do: "/#{post.slug}"
  def post_href(site, post, _), do: "/#{site.handle}/#{post.slug}"

  def home_href(_site, :subdomain), do: "/"
  def home_href(site, _), do: "/#{site.handle}"

  def rss_href(_site, :subdomain), do: "/rss.xml"
  def rss_href(site, _), do: "/#{site.handle}/rss.xml"

  def text_href(_site, :subdomain), do: "/index.txt"
  def text_href(site, _), do: "/#{site.handle}.txt"

  def post_text_href(_site, post, :subdomain), do: "/#{post.slug}.txt"
  def post_text_href(site, post, _), do: "/#{site.handle}/#{post.slug}.txt"

  def report_href(_site, _post, :subdomain), do: "/report"
  def report_href(site, _post, _), do: "/#{site.handle}/report"

  def format_date(%DateTime{} = dt) do
    Calendar.strftime(dt, "%d.%m.%Y")
  end

  def format_date(_), do: ""

  def first_url(text) when is_binary(text) do
    case Regex.run(~r/https:\/\/[^\s]+/, text) do
      [url] -> String.trim_trailing(url, ".")
      _ -> nil
    end
  end

  def first_url(_), do: nil

  def public_html(site, post, mode) do
    tokens = Enum.map(media_items(post), & &1["token"])
    html =
      (post.body_html || "")
      |> EAnyPanel.Blog.Html.scrub_public_html(tokens)
      |> EAnyPanel.Blog.Html.drop_repeated_title_html(post.title)

    Enum.reduce(media_items(post), html, fn item, acc ->
      token = item["token"]
      String.replace(acc, "/media-placeholder/#{token}", media_src(site, token, mode))
    end)
  end

  def public_excerpt(post) do
    source = EAnyPanel.Blog.Html.drop_repeated_title(post.excerpt || post.body_text || "", post.title)
    EAnyPanel.Blog.Html.excerpt(source, media_items(post))
  end
end
