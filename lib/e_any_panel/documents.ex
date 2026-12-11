defmodule EAnyPanel.Documents do
  @moduledoc """
  Personal Markdown and TSV notes.

  The encrypted database row is the copy the panel and the API read.
  Every save also writes a lossless `.md` or `.tsv` file under
  `NOTINGEN_FILES_DIR/user-<id>/`. Import reads that tree back when you
  ask it to. Existing hub entries and panel notes are left untouched.
  """

  import Ecto.Query, warn: false
  alias EAnyPanel.Repo
  alias EAnyPanel.Documents.{Document, Markdown, Mirror, Tsv}

  def root, do: Mirror.root()

  def list(user_id, opts \\ []) do
    kind = Keyword.get(opts, :kind)
    query = Keyword.get(opts, :q, "") |> to_string() |> String.trim() |> String.downcase()

    base =
      from d in Document,
        where: d.user_id == ^user_id,
        order_by: [asc: d.folder, asc: d.title]

    base =
      if kind in ["markdown", "tsv"] do
        from d in base, where: d.kind == ^kind
      else
        base
      end

    rows = Repo.all(base)

    if query == "" do
      rows
    else
      Enum.filter(rows, fn doc ->
        haystack =
          [doc.title, doc.folder, doc.body]
          |> Enum.join("\n")
          |> String.downcase()

        String.contains?(haystack, query)
      end)
    end
  end

  def get(user_id, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> Repo.get_by(Document, id: int, user_id: user_id)
      _ -> nil
    end
  end

  def get!(user_id, id) do
    get(user_id, id) || raise Ecto.NoResultsError, queryable: Document
  end

  def save(user_id, id, attrs) do
    attrs = stringify(attrs)
    existing = if id, do: get!(user_id, id), else: %Document{user_id: user_id}
    changeset = Document.changeset(existing, attrs)

    if changeset.valid? do
      kind = Ecto.Changeset.get_field(changeset, :kind)
      title = Ecto.Changeset.get_field(changeset, :title)
      folder = Ecto.Changeset.get_field(changeset, :folder) || ""
      body = Ecto.Changeset.get_field(changeset, :body) || ""
      ext = if kind == "tsv", do: "tsv", else: "md"

      with {:ok, slug} <- unique_slug(user_id, folder, slugify(title), ext, existing.id),
           {:ok, relative} <- relative_path(folder, slug, ext) do
        changeset =
          changeset
          |> Ecto.Changeset.put_change(:slug, slug)
          |> Ecto.Changeset.put_change(:relative_path, relative)
          |> Ecto.Changeset.put_change(:content_sha256, sha256(body))
          |> Ecto.Changeset.put_change(:user_id, user_id)

        case Repo.insert_or_update(changeset) do
          {:ok, doc} ->
            if existing.id && existing.relative_path &&
                 existing.relative_path != doc.relative_path do
              Mirror.delete(user_id, existing.relative_path)
            end

            Mirror.write(user_id, doc.relative_path, body)
            {:ok, doc}

          error ->
            error
        end
      else
        {:error, :invalid_folder} ->
          {:error, Ecto.Changeset.add_error(changeset, :folder, "geçersiz klasör")}
      end
    else
      {:error, changeset}
    end
  end

  def delete(user_id, id) do
    doc = get!(user_id, id)

    with {:ok, doc} <- Repo.delete(doc) do
      Mirror.delete(user_id, doc.relative_path)
      {:ok, doc}
    end
  end

  def import_tree(user_id) do
    Enum.reduce(Mirror.list_files(user_id), %{created: 0, updated: 0, same: 0, skipped: 0}, fn
      {relative, path}, acc ->
        body = path |> File.read!() |> utf8()
        sha = sha256(body)

        cond do
          String.contains?(relative, "..") ->
            %{acc | skipped: acc.skipped + 1}

          true ->
            import_file(user_id, relative, body, sha, acc)
        end
    end)
  end

  def export_tree(user_id) do
    Enum.each(list(user_id), fn doc ->
      Mirror.write(user_id, doc.relative_path, doc.body || "")
    end)

    :ok
  end

  def render(%Document{kind: kind, body: body}), do: render_body(kind, body)

  def render_body("tsv", body), do: Tsv.to_html(body || "")
  def render_body(_kind, body), do: Markdown.to_html(body || "")

  def sha256(body) do
    :crypto.hash(:sha256, body || "") |> Base.encode16(case: :lower)
  end

  def slugify(title) do
    title
    |> to_string()
    |> String.downcase()
    |> String.normalize(:nfd)
    |> String.replace(~r/\p{M}/u, "")
    |> String.replace(~r/[^\p{L}\p{N}]+/u, "-")
    |> String.trim("-")
    |> case do
      "" -> "not"
      slug -> String.slice(slug, 0, 60)
    end
  end

  defp import_file(user_id, relative, body, sha, acc) do
    kind = if String.ends_with?(relative, ".tsv"), do: "tsv", else: "markdown"

    folder =
      relative
      |> Path.dirname()
      |> case do
        "." -> ""
        dir -> dir
      end

    case Repo.get_by(Document, user_id: user_id, relative_path: relative) do
      nil ->
        title = relative |> Path.basename() |> Path.rootname()

        %Document{user_id: user_id}
        |> Document.changeset(%{
          "title" => title,
          "folder" => folder,
          "kind" => kind,
          "body" => body
        })
        |> Ecto.Changeset.put_change(:slug, Path.rootname(Path.basename(relative)))
        |> Ecto.Changeset.put_change(:relative_path, relative)
        |> Ecto.Changeset.put_change(:content_sha256, sha)
        |> Repo.insert()
        |> case do
          {:ok, _} -> %{acc | created: acc.created + 1}
          _ -> %{acc | skipped: acc.skipped + 1}
        end

      %Document{content_sha256: ^sha} ->
        %{acc | same: acc.same + 1}

      doc ->
        case doc |> Ecto.Changeset.change(%{body: body, content_sha256: sha}) |> Repo.update() do
          {:ok, _} -> %{acc | updated: acc.updated + 1}
          _ -> %{acc | skipped: acc.skipped + 1}
        end
    end
  end

  defp unique_slug(user_id, folder, slug, ext, ignore_id, n \\ 0) do
    candidate = if n == 0, do: slug, else: "#{slug}-#{n + 1}"

    case relative_path(folder, candidate, ext) do
      {:ok, relative} ->
        case Repo.get_by(Document, user_id: user_id, relative_path: relative) do
          nil -> {:ok, candidate}
          %Document{id: id} when id == ignore_id -> {:ok, candidate}
          _ when n < 40 -> unique_slug(user_id, folder, slug, ext, ignore_id, n + 1)
          _ -> {:ok, candidate <> "-#{System.unique_integer([:positive])}"}
        end

      error ->
        error
    end
  end

  defp relative_path(folder, slug, ext) do
    parts = if folder in [nil, ""], do: [], else: String.split(folder, "/")

    if Enum.any?(parts, &(&1 in ["", ".", ".."])) do
      {:error, :invalid_folder}
    else
      {:ok, Path.join(parts ++ ["#{slug}.#{ext}"])}
    end
  end

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), value}
      pair -> pair
    end)
  end

  defp utf8(body) do
    if String.valid?(body), do: body, else: ""
  end
end
