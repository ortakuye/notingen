defmodule EAnyPanel.Notes.Dox do
  @moduledoc """
  DOX (AGENTS.md) helpers for Markdown note trees.

  Does not invent AGENTS.md in every folder — only when requested or when a
  durable ownership boundary is created.
  """

  alias EAnyPanel.Notes
  alias EAnyPanel.Notes.MdNote

  @template """
  # <%= title %>

  ## Purpose
  <%= purpose %>

  ## Ownership
  - Owner: <%= owner %>
  - Path: `<%= path %>`

  ## Local Contracts
  - Markdown UTF-8; no silent NOTINGEN frontmatter on external files
  - Closer DOX wins on local detail; cannot weaken parent security rules

  ## Work Guidance
  - Read this file and every parent AGENTS.md before editing the subtree
  - Keep Child DOX Index current after structural changes

  ## Verification
  - Links resolve; orphan notes reviewed; broken wikilinks listed

  ## Child DOX Index
  <%= child_index %>
  """

  def agents_filename, do: "AGENTS.md"

  def template(attrs) do
    EEx.eval_string(@template,
      title: Map.get(attrs, :title) || Map.get(attrs, "title") || "DOX",
      purpose:
        Map.get(attrs, :purpose) || Map.get(attrs, "purpose") || "Bu klasörün çalışma sözleşmesi.",
      owner: Map.get(attrs, :owner) || Map.get(attrs, "owner") || "İlker",
      path: Map.get(attrs, :path) || Map.get(attrs, "path") || "",
      child_index: Map.get(attrs, :child_index) || Map.get(attrs, "child_index") || "- (none)"
    )
  end

  def ensure_agents(user_id, folder_path, attrs \\ %{}) do
    folder = folder_path |> to_string() |> String.trim("/")

    existing =
      Notes.list_notes(user_id, folder: folder)
      |> Enum.find(&(&1.filename == agents_filename() and is_nil(&1.deleted_at)))

    if existing do
      {:ok, existing}
    else
      body =
        template(%{
          title:
            Path.basename(folder)
            |> case do
              "" -> "Notlar"
              name -> name
            end,
          purpose: Map.get(attrs, "purpose") || Map.get(attrs, :purpose),
          owner: Map.get(attrs, "owner") || "İlker",
          path: if(folder == "", do: "Notlar", else: "Notlar/#{folder}"),
          child_index: index_children(user_id, folder)
        })

      Notes.create_note(user_id, %{
        "title" => "AGENTS",
        "folder_path" => folder,
        "filename" => agents_filename(),
        "body" => body,
        "storage_targets" =>
          Map.get(attrs, "storage_targets") || Notes.get_settings(user_id).default_targets,
        "dox_managed" => true
      })
    end
  end

  def index_children(user_id, folder) do
    folder = folder |> to_string() |> String.trim("/")
    prefix = if folder == "", do: "", else: folder <> "/"

    Notes.list_notes(user_id)
    |> Enum.reject(& &1.deleted_at)
    |> Enum.filter(fn n ->
      n.folder_path == folder or String.starts_with?(n.folder_path, prefix)
    end)
    |> Enum.group_by(&immediate_child_folder(&1.folder_path, folder))
    |> Enum.reject(fn {k, _} -> k in [nil, ""] end)
    |> Enum.map(fn {name, _} -> "- `#{name}/` — (AGENTS.md)" end)
    |> case do
      [] -> "- (none)"
      lines -> Enum.join(lines, "\n")
    end
  end

  def validate_links(user_id, %MdNote{} = note) do
    body = Notes.readable_body(note) || ""

    wiki =
      Regex.scan(~r/\[\[([^\]]+)\]\]/, body)
      |> Enum.map(fn [_, name] -> String.trim(name) end)

    md_links =
      Regex.scan(~r/\[[^\]]*\]\(([^)]+)\)/, body)
      |> Enum.map(fn [_, href] -> String.trim(href) end)
      |> Enum.filter(&String.ends_with?(&1, ".md"))

    known =
      Notes.list_notes(user_id)
      |> Enum.reject(& &1.deleted_at)
      |> Enum.flat_map(fn n ->
        [n.title, n.filename, Path.rootname(n.filename), Path.join(n.folder_path, n.filename)]
      end)
      |> MapSet.new()

    broken_wiki =
      Enum.reject(wiki, fn name ->
        MapSet.member?(known, name) or MapSet.member?(known, name <> ".md")
      end)

    broken_md =
      Enum.reject(md_links, fn href ->
        href = String.trim_leading(href, "./")
        MapSet.member?(known, href) or MapSet.member?(known, Path.basename(href))
      end)

    %{
      note_uid: note.note_uid,
      broken_wiki: broken_wiki,
      broken_md: broken_md,
      ok?: broken_wiki == [] and broken_md == []
    }
  end

  def chain(user_id, folder_path) do
    parts = folder_path |> to_string() |> String.trim("/") |> String.split("/", trim: true)

    prefixes =
      Enum.reduce(parts, [{[], ""}], fn part, acc ->
        {prev_parts, _} = hd(acc)
        next = prev_parts ++ [part]
        [{next, Enum.join(next, "/")} | acc]
      end)
      |> Enum.map(fn {_, path} -> path end)
      |> Enum.reverse()

    Enum.map(prefixes, fn path ->
      Notes.list_notes(user_id, folder: path)
      |> Enum.find(&(&1.filename == agents_filename() and is_nil(&1.deleted_at)))
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp immediate_child_folder(note_folder, parent) do
    note_folder = note_folder || ""
    parent = parent || ""

    cond do
      note_folder == parent ->
        nil

      parent == "" ->
        note_folder |> String.split("/") |> List.first()

      String.starts_with?(note_folder, parent <> "/") ->
        note_folder
        |> String.replace_prefix(parent <> "/", "")
        |> String.split("/")
        |> List.first()

      true ->
        nil
    end
  end
end
