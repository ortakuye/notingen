defmodule EAnyPanel.Documents.Mirror do
  @moduledoc """
  Writes the plaintext Markdown or TSV body under `NOTINGEN_FILES_DIR`.
  The database copy stays Cloak-encrypted. The mirror is the portable file.
  """

  require Logger

  def root do
    Application.get_env(:e_any_panel, EAnyPanel.Documents, [])
    |> Keyword.get(:root, Path.join(System.tmp_dir!(), "notingen-files"))
  end

  def user_root(user_id), do: Path.join(root(), "user-#{user_id}")

  def write(user_id, relative_path, body) do
    path = safe_join!(user_id, relative_path)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, body || "")
    :ok
  rescue
    error ->
      Logger.warning("NOTINGEN file mirror write failed: #{Exception.message(error)}")
      :error
  end

  def delete(user_id, relative_path) when is_binary(relative_path) do
    path = safe_join!(user_id, relative_path)
    File.rm(path)
    :ok
  rescue
    error ->
      Logger.warning("NOTINGEN file mirror delete failed: #{Exception.message(error)}")
      :error
  end

  def delete(_, _), do: :ok

  def list_files(user_id) do
    root = user_root(user_id)

    if File.dir?(root) do
      md = Path.wildcard(Path.join(root, "**/*.md"))
      tsv = Path.wildcard(Path.join(root, "**/*.tsv"))

      Enum.map(md ++ tsv, fn path ->
        relative =
          path
          |> Path.relative_to(root)
          |> String.replace("\\", "/")

        {relative, path}
      end)
    else
      []
    end
  end

  def safe_join!(user_id, relative_path) do
    root = user_root(user_id) |> Path.expand()
    expanded = relative_path |> to_string() |> Path.expand(root)
    prefix = root <> "/"

    if String.starts_with?(expanded, prefix) do
      expanded
    else
      raise ArgumentError, "unsafe document path"
    end
  end
end
