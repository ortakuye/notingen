defmodule EAnyPanel.Panel.Bookmark do
  use Ecto.Schema
  import Ecto.Changeset

  schema "bookmarks" do
    field :title, :string
    field :url, :string
    field :category, :string
    field :note, :string
    field :tags, :string, default: ""
    field :folder, :string, default: ""

    timestamps()
  end

  def changeset(bookmark, attrs) do
    bookmark
    |> cast(attrs, [:title, :url, :category, :note, :tags, :folder])
    |> validate_required([:title, :url])
    |> validate_length(:title, max: 250)
    |> validate_length(:tags, max: 500)
    |> validate_length(:folder, max: 200)
    |> validate_length(:note, max: 2_000)
    |> update_change(:title, &trim/1)
    |> update_change(:url, &trim/1)
    |> update_change(:folder, &normalize_label/1)
    |> update_change(:category, &normalize_label/1)
    |> update_change(:tags, &normalize_tags/1)
    |> validate_change(:url, fn :url, url ->
      uri = URI.parse(url)

      if uri.scheme in ["http", "https"] and is_binary(uri.host) and uri.host != "" do
        []
      else
        [url: "http veya https bağlantısı girin"]
      end
    end)
  end

  defp normalize_label(nil), do: ""
  defp normalize_label(value), do: String.trim(value)

  defp trim(nil), do: nil
  defp trim(value), do: String.trim(value)

  defp normalize_tags(nil), do: ""

  defp normalize_tags(tags) do
    tags
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(", ")
  end
end
