defmodule EAnyPanel.Providers.NativeBookmarks do
  @behaviour EAnyPanel.Providers.Adapter

  alias EAnyPanel.{Audit, Content, Panel}

  def id, do: "native.bookmarks"
  def label, do: "Native Bookmarks"
  def capabilities, do: ["bookmark"]
  def operations, do: [:save, :list]

  def handle(user_id, :save, args, meta) do
    url = args["url"]
    title = args["title"] || url || "Bookmark"

    attrs = %{
      "title" => title,
      "url" => url,
      "folder" => args["folder"] || "",
      "category" => args["folder"] || "",
      "tags" => args["tags"] || "",
      "note" => args["note"] || ""
    }

    case Panel.create_bookmark(attrs) do
      {:ok, bookmark} ->
        _ = Content.add_link_block(user_id, attrs)
        Audit.log(user_id, "bookmark_save", "bookmark", bookmark.id, meta, %{url: url})
        {:ok, %{id: bookmark.id, title: bookmark.title, url: bookmark.url}}

      error ->
        error
    end
  end

  def handle(_user_id, :list, _args, _meta) do
    {:ok, Enum.map(Panel.list_bookmarks(), &%{id: &1.id, title: &1.title, url: &1.url})}
  end

  def handle(_user_id, _op, _args, _meta), do: {:error, :unsupported_operation}
end
