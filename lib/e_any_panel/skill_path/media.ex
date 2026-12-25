defmodule EAnyPanel.SkillPath.Media do
  @moduledoc "Private mastery videos. Files stay under the user files root."

  alias EAnyPanel.Documents.Mirror

  def store(user_id, attempt_id, filename, bytes)
      when is_integer(user_id) and is_binary(bytes) do
    ext = safe_ext(filename)
    rel = Path.join(["skill-path", "attempts", "#{attempt_id}#{ext}"])
    path = Path.join(Mirror.user_root(user_id), rel)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, bytes)
    {:ok, rel}
  end

  def abs_path(user_id, rel) when is_integer(user_id) and is_binary(rel) do
    root = Path.expand(Mirror.user_root(user_id))
    path = Path.expand(Path.join(root, rel))

    if String.starts_with?(path, root <> "/") or path == root do
      path
    else
      nil
    end
  end

  def abs_path(_, _), do: nil

  defp safe_ext(filename) do
    ext = filename |> to_string() |> Path.extname() |> String.downcase()

    if ext in ~w(.mp4 .mov .webm .m4v .jpg .jpeg .png .webp .gif) do
      ext
    else
      ".bin"
    end
  end
end
