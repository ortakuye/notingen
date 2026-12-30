defmodule EAnyPanel.Sources.Embed do
  @moduledoc """
  Allowlisted public post embeds. The iframe address is derived from the
  shared link. Raw HTML from a paste is never rendered.
  """

  def detect(url) when is_binary(url) do
    uri = URI.parse(String.trim(url))
    host = (uri.host || "") |> String.downcase() |> String.trim_leading("www.")
    path = uri.path || ""

    cond do
      host in ["youtube.com", "m.youtube.com", "youtu.be"] ->
        youtube(url)

      host in ["instagram.com"] ->
        instagram(path)

      host in ["threads.com", "threads.net"] ->
        threads(url)

      host in ["facebook.com", "fb.watch", "m.facebook.com"] ->
        facebook(url)

      host in ["tiktok.com", "vm.tiktok.com"] ->
        tiktok(url)

      host in ["twitter.com", "x.com", "mobile.twitter.com"] ->
        x(path)

      host in ["linkedin.com"] ->
        linkedin(url)

      true ->
        nil
    end
  end

  def detect(_), do: nil

  def allowed_src?(src) when is_binary(src) do
    uri = URI.parse(src)
    host = (uri.host || "") |> String.downcase()

    uri.scheme == "https" and
      host in [
        "www.youtube-nocookie.com",
        "www.instagram.com",
        "www.threads.com",
        "www.facebook.com",
        "www.tiktok.com",
        "platform.twitter.com",
        "www.linkedin.com"
      ]
  end

  def allowed_src?(_), do: false

  defp youtube(url) do
    case EAnyPanel.SkillPath.Youtube.id(url) do
      id when is_binary(id) ->
        %{
          provider: "YouTube",
          src: "https://www.youtube-nocookie.com/embed/#{id}",
          notice: notice("YouTube")
        }

      _ ->
        nil
    end
  end

  defp instagram(path) do
    case Regex.run(~r"^/(?:p|reel|tv)/([A-Za-z0-9_-]+)", path) do
      [_, code] ->
        %{
          provider: "Instagram",
          src: "https://www.instagram.com/p/#{code}/embed",
          notice: notice("Instagram")
        }

      _ ->
        nil
    end
  end

  defp threads(url) do
    code =
      case Regex.run(~r"/(?:post|t)/([A-Za-z0-9_-]+)", url) do
        [_, code] -> code
        _ -> nil
      end

    %{
      provider: "Threads",
      src: if(code, do: "https://www.threads.com/t/#{code}/embed", else: nil),
      notice: notice("Threads")
    }
  end

  defp facebook(url) do
    src =
      "https://www.facebook.com/plugins/post.php?href=#{URI.encode_www_form(url)}&show_text=true&width=500"

    %{provider: "Facebook", src: src, notice: notice("Facebook")}
  end

  defp tiktok(url) do
    case Regex.run(~r"/video/(\d+)", url) do
      [_, id] ->
        %{
          provider: "TikTok",
          src: "https://www.tiktok.com/embed/v2/#{id}",
          notice: notice("TikTok")
        }

      _ ->
        %{
          provider: "TikTok",
          src: nil,
          oembed: "https://www.tiktok.com/oembed?url=#{URI.encode_www_form(url)}",
          notice: notice("TikTok")
        }
    end
  end

  defp x(path) do
    case Regex.run(~r"/status/(\d+)", path) do
      [_, id] ->
        %{
          provider: "X",
          src: "https://platform.twitter.com/embed/Tweet.html?id=#{id}",
          notice: notice("X")
        }

      _ ->
        nil
    end
  end

  defp linkedin(url) do
    urn =
      cond do
        match = Regex.run(~r"urn:li:(share|ugcPost|activity):(\d+)", url) ->
          "urn:li:#{Enum.at(match, 1)}:#{Enum.at(match, 2)}"

        match = Regex.run(~r"activity-(\d+)", url) ->
          "urn:li:activity:#{Enum.at(match, 1)}"

        match = Regex.run(~r"share-(\d+)", url) ->
          "urn:li:share:#{Enum.at(match, 1)}"

        true ->
          nil
      end

    if urn do
      %{
        provider: "LinkedIn",
        src: "https://www.linkedin.com/embed/feed/update/#{urn}",
        notice: notice("LinkedIn")
      }
    else
      nil
    end
  end

  defp notice(provider) do
    "Bu içerik #{provider} sitesinden gelir. Gösterince o sitenin oynatıcısı yüklenir."
  end
end
