defmodule EAnyPanel.Content.Blocks.Link do
  use EAnyPanel.Content.BlockType,
    type: "link",
    label: "Bağlantı",
    view_keys: [:links]

  def default_attrs, do: %{"url" => "", "title" => "", "folder" => "", "tags" => "", "note" => ""}

  def validate_attrs(%{"url" => url} = attrs) when is_binary(url) do
    if String.match?(url, ~r/^https?:\/\/[^\s]+$/i) do
      {:ok, attrs}
    else
      {:error, :invalid_url}
    end
  end

  def validate_attrs(attrs) when is_map(attrs), do: validate_attrs(Map.put(attrs, "url", ""))
  def validate_attrs(_), do: {:error, :invalid_attrs}

  def to_markdown(%{attrs: attrs}) do
    title = Map.get(attrs || %{}, "title") || Map.get(attrs || %{}, "url", "")
    url = Map.get(attrs || %{}, "url", "")
    "[#{title}](#{url})"
  end
end
