defmodule EAnyPanelWeb.AkisShareController do
  use EAnyPanelWeb, :controller

  alias EAnyPanel.Akis

  def create(conn, params) do
    user = conn.assigns.current_user
    url = share_url(params)
    title = params["title"]

    cond do
      is_nil(url) ->
        conn
        |> put_flash(:error, "Paylaşılacak bir bağlantı yok.")
        |> redirect(to: ~p"/admin/notingen")

      Akis.enabled?(user.id) ->
        case Akis.pin_url(user.id, url, title: title, source: "share") do
          {:ok, _} ->
            conn
            |> put_flash(:info, "Bağlantı Akış'a pinlendi.")
            |> redirect(to: ~p"/admin/notingen/akis")

          {:error, _} ->
            conn
            |> put_flash(:error, "Bağlantı pinlenemedi.")
            |> redirect(to: ~p"/admin/notingen/akis")
        end

      true ->
        query =
          %{"url" => url, "title" => title || ""}
          |> Enum.reject(fn {_k, v} -> v in [nil, ""] end)
          |> URI.encode_query()

        redirect(conn, to: "/admin/notingen?" <> query)
    end
  end

  defp share_url(params) do
    url = blank(params["url"]) || url_in(params["text"])
    if is_binary(url) and String.match?(url, ~r/^https?:\/\//i), do: url, else: nil
  end

  defp url_in(text) when is_binary(text) do
    trimmed = String.trim(text)
    if String.match?(trimmed, ~r/^https?:\/\/\S+$/i), do: trimmed, else: nil
  end

  defp url_in(_), do: nil

  defp blank(nil), do: nil
  defp blank(""), do: nil
  defp blank(value) when is_binary(value), do: String.trim(value)
  defp blank(_), do: nil
end
